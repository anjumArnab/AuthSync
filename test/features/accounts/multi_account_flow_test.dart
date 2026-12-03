// End-to-end tests of AuthSync's multi-account behaviour.
//
// How AuthSync really does multi-account: Firebase Auth keeps ONE signed-in
// user per FirebaseAuth instance. Extra accounts are not extra Firebase
// sessions. For each account the app asks the Node backend for a custom token
// (POST /api/generateCustomToken) and keeps it in secure storage. Switching
// account means FirebaseAuth.signInWithCustomToken(<that account's token>).
//
// So these tests run the REAL AuthService, MultiAccountManager,
// AccountStorageService and AccountsProvider, and fake only the edges:
//   * FirebaseAuth      -> one current user at a time; accepts a custom token
//                          only if the backend issued it, it is unrevoked and
//                          it has not expired.
//   * CustomTokenService -> enforces the same rules as the backend route: the
//                          caller must be signed in and may only request a
//                          token for their own uid.
//   * FlutterSecureStorage -> the plugin's in-memory test mock (the same one
//                          the other tests use).
// No network, no Firebase project, no Google/Facebook login is involved.
import 'dart:convert';

import 'package:authsync/features/accounts/data/account_storage_service.dart';
import 'package:authsync/features/accounts/data/multi_account_manager.dart';
import 'package:authsync/features/accounts/providers/accounts_provider.dart';
import 'package:authsync/features/auth/data/auth_service.dart';
import 'package:authsync/features/token/data/custom_token_response.dart';
import 'package:authsync/features/token/data/custom_token_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _uidA = 'uid-a';
const _uidB = 'uid-b';
const _emailA = 'a@example.com';
const _emailB = 'b@example.com';
const _passwordA = 'password-a';
const _passwordB = 'password-b';

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  String? get photoURL => null;

  _FakeUser(this.uid, this.email, this.displayName);
}

class _FakeCredential extends Fake implements UserCredential {
  @override
  final User? user;

  _FakeCredential(this.user);
}

/// Stands in for Firebase Auth + the Admin SDK's token minting.
class _Backend {
  final _users = <String, ({String uid, String password, String name})>{
    _emailA: (uid: _uidA, password: _passwordA, name: 'Ada'),
    _emailB: (uid: _uidB, password: _passwordB, name: 'Bob'),
  };

  /// custom token -> uid it was minted for
  final issued = <String, String>{};
  final revoked = <String>{};
  bool offline = false;
  int _counter = 0;

  /// Mints a custom token the way the Admin SDK does: a JWT carrying the uid
  /// and an `exp` claim. [validFor] may be negative to get an expired token.
  String mint(String uid, {Duration validFor = const Duration(hours: 1)}) {
    String enc(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
    final exp = DateTime.now().add(validFor).millisecondsSinceEpoch ~/ 1000;
    final token = '${enc({'alg': 'none'})}.${enc({
          'uid': uid,
          'exp': exp,
          'n': ++_counter
        })}.sig';
    issued[token] = uid;
    return token;
  }
}

/// One current user at a time, exactly like a real FirebaseAuth instance.
class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  final _Backend backend;
  User? _current;

  /// Every token handed to signInWithCustomToken, in order.
  final customTokenSignIns = <String>[];

  _FakeFirebaseAuth(this.backend, {User? restoredUser})
      : _current = restoredUser;

  @override
  User? get currentUser => _current;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = backend._users[email];
    if (user == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    if (user.password != password) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
    _current = _FakeUser(user.uid, email, user.name);
    return _FakeCredential(_current);
  }

  @override
  Future<UserCredential> signInWithCustomToken(String token) async {
    customTokenSignIns.add(token);
    final uid = backend.issued[token];
    final payload = CustomTokenService.extractTokenPayload(token);
    final expired = payload == null ||
        (payload['exp'] as int) <=
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (uid == null || backend.revoked.contains(token) || expired) {
      throw FirebaseAuthException(
        code: 'invalid-custom-token',
        message: 'The custom token format is incorrect or expired.',
      );
    }
    final entry = backend._users.entries.firstWhere((e) => e.value.uid == uid);
    _current = _FakeUser(uid, entry.key, entry.value.name);
    return _FakeCredential(_current);
  }

  @override
  Future<void> signOut() async => _current = null;
}

/// Mirrors the backend's /api/generateCustomToken rules.
class _FakeTokenService extends Fake implements CustomTokenService {
  final _Backend backend;
  final _FakeFirebaseAuth firebase;

  _FakeTokenService(this.backend, this.firebase);

  @override
  Future<CustomTokenResponse> generateCustomToken(String uid) async {
    if (backend.offline) {
      return CustomTokenResponse(
        success: false,
        error: 'NetworkError',
        message: 'offline',
      );
    }
    final caller = firebase.currentUser;
    if (caller == null) {
      return CustomTokenResponse(success: false, error: 'Unauthorized');
    }
    if (caller.uid != uid) {
      return CustomTokenResponse(success: false, error: 'Forbidden');
    }
    return CustomTokenResponse(
      success: true,
      customToken: backend.mint(uid),
    );
  }
}

/// The app wired the way service_locator.dart wires it.
class _App {
  final _Backend backend;
  final _FakeFirebaseAuth firebase;
  final AccountStorageService storage;
  final AuthService auth;

  _App._(this.backend, this.firebase, this.storage, this.auth);

  factory _App(_Backend backend, {User? restoredUser}) {
    final firebase = _FakeFirebaseAuth(backend, restoredUser: restoredUser);
    final storage = AccountStorageService();
    final manager = MultiAccountManager(
      storageService: storage,
      tokenService: _FakeTokenService(backend, firebase),
      auth: firebase,
    );
    return _App._(
        backend, firebase, storage, AuthService(manager, auth: firebase));
  }

  /// A process restart: every in-memory object is rebuilt, secure storage
  /// survives, and Firebase restores its own persisted current user.
  _App restart() => _App(backend, restoredUser: firebase.currentUser);

  Future<void> signInA() =>
      auth.signInWithEmail(email: _emailA, password: _passwordA);
  Future<void> signInB() =>
      auth.signInWithEmail(email: _emailB, password: _passwordB);

  Future<Set<String>> storedUids() async =>
      (await storage.getAllAccounts()).map((a) => a.uid).toSet();

  Future<String> storedToken(String uid) async =>
      (await storage.getAccount(uid))!.customToken;

  /// Replaces the saved record of [uid] (e.g. to simulate an old token).
  Future<void> overwriteToken(String uid, String token,
      {DateTime? lastUsedAt}) async {
    final account = (await storage.getAccount(uid))!;
    await storage.storeAccount(
        account.copyWith(customToken: token, lastUsedAt: lastUsedAt));
  }
}

void main() {
  late _Backend backend;
  late _App app;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    backend = _Backend();
    app = _App(backend);
  });

  // -------------------------------------------------------------------------
  group('A. multi-account sign-in', () {
    test('signing in with account A adds it and makes it active', () async {
      await app.signInA();

      final accounts = await app.storage.getAllAccounts();
      expect(accounts.map((a) => a.uid), [_uidA]);
      expect(accounts.single.email, _emailA);
      expect(accounts.single.displayName, 'Ada');
      expect(await app.storage.getActiveAccountUid(), _uidA);
      expect(app.firebase.currentUser?.uid, _uidA);
    });

    test('signing in with account B keeps A and makes B active', () async {
      await app.signInA();
      await app.signInB();

      expect(await app.storedUids(), {_uidA, _uidB});
      expect((await app.auth.getActiveStoredAccount())?.uid, _uidB);
      expect(app.firebase.currentUser?.uid, _uidB);
      expect(await app.auth.getStoredAccountCount(), 2);
    });

    test('signing in again with the same account does not duplicate it',
        () async {
      await app.signInA();
      await app.signInB();
      await app.signInA();

      expect(await app.auth.getStoredAccountCount(), 2);
      expect(await app.storage.getActiveAccountUid(), _uidA);
    });

    test('sign-in with a wrong password saves nothing', () async {
      await expectLater(
        app.auth.signInWithEmail(email: _emailA, password: 'nope'),
        throwsA(isA<String>()),
      );

      expect(await app.storage.getAllAccounts(), isEmpty);
      expect(app.firebase.currentUser, isNull);
    });
  });

  // -------------------------------------------------------------------------
  group('B. account switching', () {
    setUp(() async {
      await app.signInA();
      await app.signInB();
    });

    test('A -> B -> A: active account follows and nothing is dropped',
        () async {
      var response = await app.auth.switchToAccount(_uidA);
      expect(response.result, AccountSwitchResult.success);
      expect(await app.storage.getActiveAccountUid(), _uidA);
      expect(app.firebase.currentUser?.uid, _uidA);

      response = await app.auth.switchToAccount(_uidB);
      expect(response.result, AccountSwitchResult.success);
      expect(response.account?.uid, _uidB);
      expect(await app.storage.getActiveAccountUid(), _uidB);
      expect(app.firebase.currentUser?.uid, _uidB);
      expect(await app.storedUids(), {_uidA, _uidB},
          reason: 'switching to B must not remove A');

      response = await app.auth.switchToAccount(_uidA);
      expect(response.result, AccountSwitchResult.success);
      expect(await app.storage.getActiveAccountUid(), _uidA);
      expect(app.firebase.currentUser?.uid, _uidA);
      expect(await app.storedUids(), {_uidA, _uidB},
          reason: 'switching back to A must not remove B');
    });

    test('switching marks the account as most recently used', () async {
      await app.auth.switchToAccount(_uidA);
      expect((await app.auth.getAllStoredAccounts()).first.uid, _uidA);

      await app.auth.switchToAccount(_uidB);
      expect((await app.auth.getAllStoredAccounts()).first.uid, _uidB);
    });

    test('switching to an unknown account fails and changes nothing', () async {
      final response = await app.auth.switchToAccount('uid-missing');

      expect(response.result, AccountSwitchResult.userNotFound);
      expect(app.firebase.currentUser?.uid, _uidB);
      expect(await app.storage.getActiveAccountUid(), _uidB);
      expect(await app.storedUids(), {_uidA, _uidB});
    });

    test('AccountsProvider drives the same switch from the accounts screen',
        () async {
      final provider = AccountsProvider(app.auth);
      await provider.load();
      expect(provider.accounts.map((a) => a.uid).toSet(), {_uidA, _uidB});
      expect(provider.accounts[provider.selectedIndex].uid, _uidB,
          reason: 'the active account is preselected');

      provider.select(provider.accounts.indexWhere((a) => a.uid == _uidA));
      final result = await provider.switchSelected();

      expect(result.outcome, AccountsOutcome.success);
      expect(app.firebase.currentUser?.uid, _uidA);
      expect(provider.accounts[provider.selectedIndex].uid, _uidA);
      expect(provider.accounts, hasLength(2));
    });

    test('AccountsProvider does not re-switch to the signed-in account',
        () async {
      final provider = AccountsProvider(app.auth);
      await provider.load();
      final before = app.firebase.customTokenSignIns.length;

      final result = await provider.switchSelected(); // B is selected

      expect(result.outcome, AccountsOutcome.info);
      expect(app.firebase.customTokenSignIns.length, before);
    });
  });

  // -------------------------------------------------------------------------
  group('C. persistence across restarts', () {
    test('saved accounts and the active account are restored', () async {
      await app.signInA();
      await app.signInB();
      await app.auth.switchToAccount(_uidA);

      final restarted = app.restart();

      expect(await restarted.storedUids(), {_uidA, _uidB});
      expect((await restarted.auth.getActiveStoredAccount())?.uid, _uidA);
      expect(restarted.firebase.currentUser?.uid, _uidA);

      final provider = AccountsProvider(restarted.auth);
      await provider.load();
      expect(provider.accounts, hasLength(2));
      expect(provider.accounts[provider.selectedIndex].uid, _uidA);
    });

    test('stored profile data survives a restart intact', () async {
      await app.signInA();
      final before = (await app.storage.getAccount(_uidA))!;

      final after = (await app.restart().storage.getAccount(_uidA))!;

      expect(after.email, before.email);
      expect(after.displayName, before.displayName);
      expect(after.label, before.label);
      expect(after.customToken, before.customToken);
      expect(after.createdAt, before.createdAt);
    });

    test('a persisted token still switches accounts after a restart', () async {
      await app.signInA();
      await app.signInB();

      final restarted = app.restart(); // Firebase restores B
      final response = await restarted.auth.switchToAccount(_uidA);

      expect(response.result, AccountSwitchResult.success);
      expect(restarted.firebase.currentUser?.uid, _uidA);
    });

    test('with no active account saved, the list still loads', () async {
      await app.signInA();
      await app.signInB();
      await app.auth.signOut(); // clears the active account, keeps the list

      final restarted = app.restart();

      expect(await restarted.storedUids(), {_uidA, _uidB});
      expect(await restarted.auth.getActiveStoredAccount(), isNull);
      final provider = AccountsProvider(restarted.auth);
      await provider.load();
      expect(provider.accounts, hasLength(2));
      expect(provider.selectedIndex, 0, reason: 'falls back to the first one');
    });
  });

  // -------------------------------------------------------------------------
  group('D. account isolation', () {
    setUp(() async {
      await app.signInA();
      await app.signInB();
    });

    test('each account stores a token minted for that account only', () async {
      final tokenA = await app.storedToken(_uidA);
      final tokenB = await app.storedToken(_uidB);

      expect(tokenA, isNot(tokenB));
      expect(backend.issued[tokenA], _uidA);
      expect(backend.issued[tokenB], _uidB);
    });

    test('signing in B does not touch the saved record of A', () async {
      final a = (await app.storage.getAccount(_uidA))!;

      expect(a.email, _emailA);
      expect(a.displayName, 'Ada');
      expect(backend.issued[a.customToken], _uidA);
    });

    test('A -> B -> A signs in to Firebase with each account\'s own token',
        () async {
      final tokenA = await app.storedToken(_uidA);
      final tokenB = await app.storedToken(_uidB);
      app.firebase.customTokenSignIns.clear();

      await app.auth.switchToAccount(_uidA);
      expect(app.firebase.currentUser?.uid, _uidA);
      await app.auth.switchToAccount(_uidB);
      expect(app.firebase.currentUser?.uid, _uidB);
      await app.auth.switchToAccount(_uidA);
      expect(app.firebase.currentUser?.uid, _uidA);

      expect(app.firebase.customTokenSignIns, [tokenA, tokenB, tokenA]);
      expect(await app.storedToken(_uidA), tokenA,
          reason: 'A\'s credentials are restored unchanged');
      expect(await app.storedToken(_uidB), tokenB);
    });

    test('only one Firebase session exists; the other account is just data',
        () async {
      await app.auth.switchToAccount(_uidA);

      // The saved B record is a profile + token, not a live session.
      expect(app.firebase.currentUser?.uid, _uidA);
      expect(await app.storage.accountExists(_uidB), isTrue);
      expect(app.auth.getCurrentUserEmail(), _emailA);
    });

    test('the backend rule: a signed-in user cannot mint a token for another',
        () async {
      // Signed in as B; asking for A's token must be refused, which is why a
      // token can only be refreshed while its own account is signed in.
      final service = _FakeTokenService(backend, app.firebase);

      final response = await service.generateCustomToken(_uidA);

      expect(response.success, isFalse);
      expect(response.error, 'Forbidden');
    });
  });

  // -------------------------------------------------------------------------
  group('E. removal and session handling', () {
    setUp(() async {
      await app.signInA();
      await app.signInB(); // B is active and signed in
    });

    test('removing the active account B keeps A and clears the active one',
        () async {
      await app.auth.removeStoredAccount(_uidB);

      expect(await app.storedUids(), {_uidA});
      expect(await app.storage.getActiveAccountUid(), isNull);

      // The accounts screen then falls back to the remaining account.
      final provider = AccountsProvider(app.auth);
      await provider.load();
      expect(provider.accounts.single.uid, _uidA);
      expect(provider.selectedIndex, 0);
    });

    test('removing a non-active account leaves the active one alone', () async {
      await app.auth.removeStoredAccount(_uidA);

      expect(await app.storedUids(), {_uidB});
      expect(await app.storage.getActiveAccountUid(), _uidB);
      expect(app.firebase.currentUser?.uid, _uidB);
    });

    test('AccountsProvider.remove updates the list and keeps the others',
        () async {
      final provider = AccountsProvider(app.auth);
      await provider.load();

      final result = await provider
          .remove(provider.accounts.firstWhere((a) => a.uid == _uidB));

      expect(result.outcome, AccountsOutcome.success);
      expect(provider.accounts.map((a) => a.uid), [_uidA]);
    });

    test('after removing B, switching to A still works', () async {
      await app.auth.removeStoredAccount(_uidB);

      final response = await app.auth.switchToAccount(_uidA);

      expect(response.result, AccountSwitchResult.success);
      expect(await app.storage.getActiveAccountUid(), _uidA);
    });

    test('signing out clears the active account but keeps both saved',
        () async {
      await app.auth.signOut();

      expect(app.firebase.currentUser, isNull);
      expect(await app.storage.getActiveAccountUid(), isNull);
      expect(await app.storedUids(), {_uidA, _uidB});
    });

    test('a signed-out user can switch back into a saved account', () async {
      await app.auth.signOut();

      final response = await app.auth.switchToAccount(_uidA);

      expect(response.result, AccountSwitchResult.success);
      expect(app.firebase.currentUser?.uid, _uidA);
    });

    test('clearAllAccountsAndSignOut empties storage and the session',
        () async {
      await app.auth.clearAllAccountsAndSignOut();

      expect(await app.storage.getAllAccounts(), isEmpty);
      expect(await app.storage.getActiveAccountUid(), isNull);
      expect(app.firebase.currentUser, isNull);
    });

    group('expired, revoked and unavailable sessions', () {
      test('an expired token reports tokenExpired and keeps the session',
          () async {
        await app.overwriteToken(
          _uidA,
          backend.mint(_uidA, validFor: const Duration(minutes: -5)),
        );

        final response = await app.auth.switchToAccount(_uidA);

        expect(response.result, AccountSwitchResult.tokenExpired);
        expect(app.firebase.currentUser?.uid, _uidB,
            reason: 'a failed switch must not sign the user out of B');
        expect(await app.storage.getActiveAccountUid(), _uidB);
        expect(await app.storedUids(), {_uidA, _uidB});
      });

      test('a token cleaned up as stale forces a fresh sign-in', () async {
        // cleanupExpiredTokens blanks tokens of accounts unused for 50+ min.
        await app.overwriteToken(
          _uidA,
          await app.storedToken(_uidA),
          lastUsedAt: DateTime.now().subtract(const Duration(hours: 2)),
        );
        await app.auth.cleanupExpiredTokens();
        expect(await app.storedToken(_uidA), isEmpty);

        final response = await app.auth.switchToAccount(_uidA);

        expect(response.result, AccountSwitchResult.tokenExpired);
        expect(app.firebase.currentUser?.uid, _uidB);
      });

      test('a token that is about to expire is refreshed and the switch works',
          () async {
        final nearlyExpired =
            backend.mint(_uidA, validFor: const Duration(minutes: 1));
        await app.overwriteToken(_uidA, nearlyExpired);

        final response = await app.auth.switchToAccount(_uidA);

        expect(response.result, AccountSwitchResult.success);
        expect(app.firebase.currentUser?.uid, _uidA);
        final refreshed = await app.storedToken(_uidA);
        expect(refreshed, isNot(nearlyExpired));
        expect(backend.issued[refreshed], _uidA);
        expect(CustomTokenService.isTokenLikelyExpired(refreshed), isFalse);
        expect(await app.storage.getActiveAccountUid(), _uidA);
      });

      test('a token the server rejects reports tokenInvalid', () async {
        final token = await app.storedToken(_uidA);
        backend.revoked.add(token); // looks valid locally, Firebase refuses

        final response = await app.auth.switchToAccount(_uidA);

        expect(response.result, AccountSwitchResult.tokenInvalid);
        expect(app.firebase.currentUser?.uid, _uidB);
        expect(await app.storedUids(), {_uidA, _uidB});
      });

      test('switchToAccountWithFallback drops only the dead account', () async {
        backend.revoked.add(await app.storedToken(_uidA));

        final response = await app.auth.switchToAccountWithFallback(_uidA);

        expect(response.result, AccountSwitchResult.tokenInvalid);
        expect(response.message, contains('removed'));
        expect(await app.storedUids(), {_uidB});
        expect(app.firebase.currentUser?.uid, _uidB);
      });

      test('AccountsProvider asks for the password when the token is dead',
          () async {
        await app.overwriteToken(
          _uidA,
          backend.mint(_uidA, validFor: const Duration(minutes: -5)),
        );
        final provider = AccountsProvider(app.auth);
        await provider.load();
        provider.select(provider.accounts.indexWhere((a) => a.uid == _uidA));

        final result = await provider.switchSelected();

        expect(result.outcome, AccountsOutcome.needsPassword);
        expect(result.account?.uid, _uidA);
        expect(app.firebase.currentUser?.uid, _uidB);
      });

      test('re-authenticating with the password restores the account',
          () async {
        final dead = backend.mint(_uidA, validFor: const Duration(minutes: -5));
        await app.overwriteToken(_uidA, dead);
        final provider = AccountsProvider(app.auth);
        await provider.load();
        final accountA = provider.accounts.firstWhere((a) => a.uid == _uidA);

        final result = await provider.reauthenticate(accountA, _passwordA);

        expect(result.outcome, AccountsOutcome.success);
        expect(app.firebase.currentUser?.uid, _uidA);
        expect(await app.storage.getActiveAccountUid(), _uidA);
        final fresh = await app.storedToken(_uidA);
        expect(fresh, isNot(dead));
        expect(backend.issued[fresh], _uidA);
        expect(await app.storedUids(), {_uidA, _uidB});
      });

      test('re-authenticating with a wrong password changes nothing', () async {
        final dead = backend.mint(_uidA, validFor: const Duration(minutes: -5));
        await app.overwriteToken(_uidA, dead);
        final provider = AccountsProvider(app.auth);
        await provider.load();
        final accountA = provider.accounts.firstWhere((a) => a.uid == _uidA);

        final result = await provider.reauthenticate(accountA, 'wrong');

        expect(result.outcome, AccountsOutcome.error);
        expect(app.firebase.currentUser?.uid, _uidB);
        expect(await app.storedToken(_uidA), dead);
      });

      test('with the backend unreachable, sign-in works but is not saved',
          () async {
        backend.offline = true;
        await app.auth.signOut();
        await app.auth.removeStoredAccount(_uidA);
        await app.auth.removeStoredAccount(_uidB);

        await app.signInA();

        expect(app.firebase.currentUser?.uid, _uidA);
        expect(await app.storage.getAllAccounts(), isEmpty);
      });
    });
  });
}
