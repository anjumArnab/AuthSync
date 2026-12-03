# AuthSync CI/CD setup

Every push to `main`, every pull request targeting `main`, and every manual
run starts the workflow in [.github/workflows/ci.yml](.github/workflows/ci.yml).
It checks the Flutter app (format, analysis, multi-account tests), builds an
Android release APK, and installs and tests the Node.js backend.

Nothing is deployed. The backend is never published and no release is created.

## 1. Architecture

```
push to main / PR to main / manual run
        |
        +--> flutter-ci ------------> android-build
        |    format, analyze,         release APK uploaded as
        |    multi-account tests      "authsync-release-apk"
        |
        +--> backend-ci
             npm ci, npm test
```

- `android-build` waits for `flutter-ci` (`needs:`) and is skipped if it fails.
- `backend-ci` is independent and runs in parallel.
- A job failing marks the whole run red. The three jobs are separate, so you
  can see which part broke.

## 2. Jobs and steps

### `flutter-ci` (Flutter CI)

| Step | What it does |
| --- | --- |
| Checkout | Fetches the repository. |
| Set up Flutter | Installs Flutter **3.41.9** (stable) with caching. See the version note below. |
| Install dependencies | `flutter pub get` |
| Check formatting | `dart format --output=none --set-exit-if-changed lib test`. Fails if any file would be reformatted. It runs after `pub get` (the formatter needs the package config to read `analysis_options.yaml` and the project's language version) but before the Firebase config is restored, so it checks only committed code (the generated `firebase_options.dart` is not in `dart format` style). |
| Restore Firebase client config | Writes the `FIREBASE_OPTIONS_DART` secret to `lib/firebase_options.dart` (git-ignored, but imported by `lib/main.dart`, so `flutter analyze` needs it). Pull requests from forks have no secrets and use the placeholder in [.github/ci/firebase_options_stub.dart](.github/ci/firebase_options_stub.dart) instead. A non-fork run with the secret missing fails with a clear message. |
| Analyze | `flutter analyze`. Fails on any issue, including infos. |
| Multi-account authentication tests | `flutter test` on the new multi-account suite plus the two existing test files for the same classes (listed in section 4). Fails if any test fails. |

### `android-build` (Android release APK)

Runs only after `flutter-ci` succeeds, and not for fork PRs (they have no secrets).

| Step | What it does |
| --- | --- |
| Set up Java | Temurin 17 (required by the Android Gradle Plugin 8.7) with a Gradle cache. |
| Set up Flutter | Same pinned version as above. |
| Restore Firebase client config | Writes `FIREBASE_OPTIONS_DART` to `lib/firebase_options.dart` and `GOOGLE_SERVICES_JSON` to `android/app/google-services.json` (also git-ignored). Fails if either secret is missing, or if the Google services file is not valid JSON. The contents are never printed. |
| Build release APK | `flutter build apk --release`. Uses the project's `release` build type, which is signed with the **debug key** (`android/app/build.gradle`), so no keystore is needed. |
| Upload APK | `actions/upload-artifact@v4`, artifact **`authsync-release-apk`**, file `app-release.apk`, kept for **7 days**. Fails if the APK was not produced. |

### `backend-ci` (Backend CI)

Runs in `authsync-server/`. Needs no secrets.

| Step | What it does |
| --- | --- |
| Set up Node.js | Node 20 (the server requires 18 or newer) with the npm cache. |
| Install dependencies | `npm ci`. Fails if `package-lock.json` and `package.json` disagree. |
| Run backend tests | `npm test`, the repository's existing `node --test` script (5 tests that start the Express app and need no Firebase credentials). No new backend tests were added. |

The Flutter build does **not** depend on anything the backend generates. The
app reads the backend URL from `lib/core/constants/api_constants.dart`.

### Flutter version note and two lockfile fixes

`pubspec.lock` needs Dart 3.11, so Flutter 3.41 or newer. The Android project
uses Gradle 8.10.2, Android Gradle Plugin 8.7.0 and Kotlin 1.8.22.

- Flutter **3.41** accepts that Android setup (it only warns about Kotlin).
- Flutter **3.44** and newer reject Kotlin 1.8.22 (they need 2.0 or newer), and
  **3.47** additionally needs Gradle 8.14 and AGP 8.11.1 (verified locally).

So the workflow pins **3.41.9**. Moving to a newer Flutter means upgrading the
Android build files first, then changing `FLUTTER_VERSION` in the workflow.

Two lockfiles were stale and had to be refreshed for the pipeline to pass:

- `pubspec.lock` pinned `google_fonts 6.2.1`, which does not compile on
  Flutter 3.41 or newer (`FontWeight` can no longer be a constant map key).
  The APK build failed on it. `flutter pub upgrade google_fonts` moved it to
  6.3.3 (inside the existing `^6.2.1` constraint) and nothing else changed.
- `authsync-server/package-lock.json` did not match `package.json`, so `npm ci`
  refused to run. It was regenerated with `npm install --package-lock-only`.

Both files must be committed for CI to be green. Until `pubspec.lock` is
committed, the format, analyze and test steps pass but the APK build fails.

## 3. How multi-account works, and what the tests rely on

Firebase Auth holds **one signed-in user per `FirebaseAuth` instance**. AuthSync
does not keep several Firebase sessions. Instead:

1. After a sign-in, `MultiAccountManager.addCurrentAccountToStorage` asks the
   backend (`POST /api/generateCustomToken`) for a **custom token** for that
   user. The backend only issues a token for the caller's own uid.
2. The profile and that token are saved in encrypted storage
   (`AccountStorageService`, backed by `flutter_secure_storage`) as a
   `StoredAccount`, and the account is marked active.
3. Switching (`MultiAccountManager.switchToAccount`) calls
   `FirebaseAuth.signInWithCustomToken` with the target account's stored token,
   which replaces the current Firebase session, then marks it active.
4. If the stored token is expired or about to expire, the app tries to sign in
   with it anyway to mint a fresh one. If Firebase refuses, the result is
   `tokenExpired` and the UI asks for the password
   (`AccountsProvider.reauthenticate`).

## 4. Multi-account test scenarios

File: [test/features/accounts/multi_account_flow_test.dart](test/features/accounts/multi_account_flow_test.dart)
(34 tests).

The tests run the **real** `AuthService`, `MultiAccountManager`,
`AccountStorageService` and `AccountsProvider`. Only the edges are replaced:

- **`FirebaseAuth`**: a fake that holds one current user at a time, accepts a
  custom token only if it was issued, not revoked and not expired, and records
  every token it was asked to sign in with.
- **`CustomTokenService`**: a fake that applies the backend's rules (caller must
  be signed in, and may only request a token for their own uid).
- **`FlutterSecureStorage`**: the plugin's own in-memory test mock.

No network, no Firebase project, no Google or Facebook login and no real
credentials are involved. Google and Facebook sign-in are not exercised; after
they return a Firebase user they go through the same
`addCurrentAccountToStorage` path that the email sign-in tests cover.

| Group | Scenarios |
| --- | --- |
| **A. Sign-in** | Account A is added and active. Signing in as B keeps A and makes B active. Signing in again as A does not duplicate it. A wrong password saves nothing. |
| **B. Switching** | A to B to A: the active account follows each switch and neither saved account is dropped. Switching updates "last used" order. An unknown uid fails and changes nothing. The accounts screen provider performs the same switch, and does not re-switch to the account already signed in. |
| **C. Persistence** | After rebuilding every service (a simulated restart) the saved accounts, their data and the active account come back; a persisted token still switches accounts; with no active account saved the list still loads. |
| **D. Isolation** | Each stored token was minted for its own uid. Signing in as B leaves A's record untouched. During A to B to A, Firebase receives exactly A's token, then B's, then A's, and the stored tokens do not change. Only one Firebase session exists at a time. The backend refuses a token request for another user. |
| **E. Removal and sessions** | Removing the active account B keeps A and clears the active marker (the accounts screen then selects A). Removing a non-active account leaves the active one. Sign-out keeps both saved accounts. Clearing everything empties storage and the session. Expired token gives `tokenExpired` and the current session is kept. A token cleaned up as stale gives `tokenExpired`. A token about to expire is refreshed and the switch succeeds. A server-rejected token gives `tokenInvalid`. `switchToAccountWithFallback` removes only the dead account. The provider asks for a password, and re-authenticating restores the account (a wrong password changes nothing). With the backend unreachable, sign-in works but the account is not saved. |

The suite was also checked to be able to fail: deliberately breaking the
switch logic (wrong token) and the removal logic (active account not cleared)
made tests fail.

The two existing files that CI also runs are
`test/features/accounts/accounts_provider_test.dart` and
`test/features/auth/auth_service_sign_in_test.dart`.

## 5. Running locally

Use Flutter 3.41.x if you want to match CI exactly (newer versions run the
tests fine but cannot build the Android app, see the version note).

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test   # formatting
flutter analyze                                            # needs lib/firebase_options.dart

# multi-account suite only
flutter test test/features/accounts/multi_account_flow_test.dart

# exactly what CI runs
flutter test test/features/accounts/multi_account_flow_test.dart \
  test/features/accounts/accounts_provider_test.dart \
  test/features/auth/auth_service_sign_in_test.dart

# whole Flutter test suite
flutter test

# APK (needs lib/firebase_options.dart and android/app/google-services.json)
flutter build apk --release

# backend
cd authsync-server && npm ci && npm test
```

The tests themselves do not need `firebase_options.dart` or
`google-services.json`.

## 6. GitHub secrets

Both secrets hold Firebase **client** configuration. This is the same kind of
data that ships inside every APK, but both files are git-ignored in this
repository, so CI needs them as secrets.

| Secret | Content | Source file in your checkout |
| --- | --- | --- |
| `FIREBASE_OPTIONS_DART` | The whole text of the file | `lib/firebase_options.dart` (generated by `flutterfire configure`) |
| `GOOGLE_SERVICES_JSON` | The whole text of the file | `android/app/google-services.json` (Firebase console, Project settings, Your apps, Android) |

To add them:

1. Open the repository on GitHub, then **Settings**, **Secrets and variables**, **Actions**.
2. Click **New repository secret**.
3. Name: `FIREBASE_OPTIONS_DART`. Secret: paste the full contents of
   `lib/firebase_options.dart`. Click **Add secret**.
4. Repeat with name `GOOGLE_SERVICES_JSON` and the full contents of
   `android/app/google-services.json`.

Copy the file contents with, for example, `clip < lib/firebase_options.dart`
(Windows) or `pbcopy < lib/firebase_options.dart` (macOS). Paste the text
exactly as it is, without extra quoting.

Make sure both files come from the **same Firebase project**. Note that your
local `firebase.json` currently names a different project than the committed
one; use whichever project you actually want CI builds to use, and regenerate
both files from it.

**Never put these in repository secrets for this workflow, and never commit
them:** Firebase Admin service-account keys (`serviceAccountKey.json`,
`FIREBASE_SERVICE_ACCOUNT_KEY`), signing keystores, or any API secret. The
workflow does not need them: the backend tests run without Firebase
credentials and the APK is signed with the debug key, not a private keystore. Keep the
Admin key only on the server that runs the backend.

How the workflow protects secrets:

- `permissions: contents: read` limits the token.
- The workflow uses the `pull_request` event, never `pull_request_target`. For
  pull requests from forks GitHub does not pass secrets at all; the workflow
  detects this, uses a placeholder Firebase options file, runs the checks that
  do not need secrets, and skips the APK job.
- Secrets are written to files through environment variables and never echoed.

## 7. Triggering the workflow

- **Automatically:** push to `main`, or open or update a pull request into `main`.
- **Manually:** GitHub, **Actions** tab, **CI** workflow, **Run workflow**, pick
  a branch, run. (GitHub CLI: `gh workflow run ci.yml --ref <branch>`.)

## 8. Inspecting failed logs

1. Open the **Actions** tab and click the failed run.
2. Click the red job (for example **Flutter CI**) and expand the red step.
   Failing tests are printed with their names and the failed `expect`.
3. Format failures list the files that need `dart format`. Fix locally with
   `dart format lib test`.
4. **Re-run failed jobs** reruns only what failed. Turn on "Enable debug
   logging" in the re-run dialog for more detail.

## 9. Downloading the APK

1. Open the successful run in the **Actions** tab.
2. Scroll to **Artifacts** at the bottom of the run summary.
3. Click **authsync-release-apk** to download a zip containing `app-release.apk`.
4. Unzip, copy the APK to an Android device and install it (allow installs from
   unknown sources), or run `adb install app-release.apk`.

Artifacts expire after 7 days. The APK is a release build (optimized, no debug
tooling) but it is signed with the **debug key** and has the default
`com.example.authsync` application id, so it is for testing and sideloading
only. It cannot be uploaded to the Play Store; that needs a private keystore,
stored as repository secrets, and a unique application id.

## 10. Limitations and future improvements

- **The workflow has not run on GitHub yet.** Each step's commands were run
  locally with Flutter 3.41.9 and Node 20/npm 10, but the YAML itself, the
  GitHub-hosted runner environment, the caches, the secret handling and the
  artifact upload have not been exercised. The first real run is the real test.
- **Flutter is pinned to 3.41.9** because of the Android toolchain (see the
  version note). Upgrading Gradle, AGP and Kotlin would allow a current Flutter.
  The build also prints a warning that Kotlin 1.8.22 support will be dropped.
- **Fakes, not Firebase.** The tests do not talk to Firebase or the backend.
  They prove AuthSync's account-management logic against a faithful single
  session model, not that Firebase accepts the tokens the real backend mints.
  A next step is an integration test against the Firebase Authentication
  Emulator plus the backend with the Admin SDK pointed at the emulator
  (`FIREBASE_AUTH_EMULATOR_HOST`). That needs a Java runtime and
  `firebase-tools` in CI.
- **Google, Facebook and phone sign-in** are not exercised by tests (they need
  real provider interaction).
- **Fork PRs** run format, analyze and tests but no APK.
- **Stored tokens last about an hour.** `isTokenLikelyExpired` treats a token as
  expired five minutes before its `exp`, and refreshing needs the old token to
  still work, so switching to an account that has not been used for over an
  hour will normally ask for that account's password. The tests document this
  behaviour; it is how the app is designed today.
- No private-key release signing, Play Store upload, iOS build, or backend deployment.
- No dependency scanning or caching of the pub cache beyond the Flutter action's
  own cache.
