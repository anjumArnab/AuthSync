# AuthSync CI/CD setup

GitHub Actions checks the project and builds an Android release APK
automatically. The workflow file is `.github/workflows/ci.yml`.

It runs when you:
- push to `main`
- open or update a pull request into `main`
- start it by hand: **Actions** tab → **CI** → **Run workflow**

Nothing is deployed.

## What it does

Three jobs:

1. **Flutter CI**
   - installs packages (`flutter pub get`)
   - checks formatting (`dart format`)
   - runs `flutter analyze`
   - runs the multi-account tests
2. **Android release APK** (starts only if Flutter CI passes)
   - builds `flutter build apk --release`
   - uploads `app-release.apk` as the artifact **`authsync-release-apk`** (kept 7 days)
3. **Backend CI** (runs on its own)
   - `npm ci` and `npm test` in `authsync-server/`

If any step fails, the run fails.

The release APK is signed with the **debug key** (see `android/app/build.gradle`).
It is good for testing and installing on a phone, not for the Play Store.

## Multi-account tests

File: `test/features/accounts/multi_account_flow_test.dart` (34 tests).

How AuthSync works: Firebase allows only **one signed-in user** at a time. So the
app saves a custom token for each account and signs in with that token when you
switch accounts.

The tests use the real app code. Only Firebase Auth and the token server are
mocked, so no network, no real login and no real credentials are used.

They check:
- **Sign-in:** accounts are added, no duplicates, the latest one is active.
- **Switching:** A → B → A works and no account is lost.
- **Restart:** saved accounts and the active account come back.
- **Isolation:** each account always uses its own token.
- **Removal and bad sessions:** removing one account keeps the other; expired or
  rejected tokens are handled and the current session is kept.

Google, Facebook and phone login are not tested.

## Secrets you must add

Go to GitHub: **Settings → Secrets and variables → Actions → New repository secret**.

| Name | Paste the full contents of |
| --- | --- |
| `FIREBASE_OPTIONS_DART` | `lib/firebase_options.dart` |
| `GOOGLE_SERVICES_JSON` | `android/app/google-services.json` |

Both files must come from the same Firebase project. They are git-ignored, so
CI needs them as secrets.

Never add Firebase Admin keys, keystores or API secrets.

Pull requests from forks get no secrets. For them CI uses a placeholder file,
runs the checks and skips the APK job.

## Run it on your computer

Use Flutter 3.41.x to match CI.

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test test/features/accounts/multi_account_flow_test.dart
flutter build apk --release        # needs the two Firebase files
cd authsync-server && npm ci && npm test
```

## Get the APK

1. GitHub → **Actions** → open a finished run.
2. Scroll to **Artifacts** and download **authsync-release-apk**.
3. Unzip it and install `app-release.apk` on your phone.

## If a run fails

Open the run, click the red job, and expand the red step to read the log.
Formatting errors are fixed locally with `dart format lib test`.

## Good to know

- **Flutter is pinned to 3.41.9.** Newer Flutter versions reject the project's
  Android setup (old Kotlin, Gradle and Android plugin). Upgrade those first if
  you want a newer Flutter.
- **Two lock files were out of date and were fixed:** `pubspec.lock`
  (`google_fonts` 6.2.1 → 6.3.3, which did not compile) and
  `authsync-server/package-lock.json` (`npm ci` refused it). Commit both, or the
  APK build and backend job fail.
- **Format check order:** it runs after `pub get` but before the Firebase file is
  restored, because the generated `firebase_options.dart` is not in `dart format`
  style.
- **Stored tokens last about an hour.** Switching to an account unused for longer
  usually asks for that account's password. This is how the app works today.
- **Not covered yet:** tests against the Firebase Emulator, iOS builds, Play Store
  signing and upload, and backend deployment.
