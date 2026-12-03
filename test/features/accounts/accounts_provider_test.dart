import 'package:authsync/features/accounts/data/account_switching_response.dart';
import 'package:authsync/features/accounts/data/multi_account_manager.dart';
import 'package:authsync/features/accounts/data/stored_account.dart';
import 'package:authsync/features/accounts/providers/accounts_provider.dart';
import 'package:authsync/features/auth/data/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

StoredAccount account(String uid) => StoredAccount(
      uid: uid,
      email: '$uid@example.com',
      customToken: 'token-$uid',
      label: 'Account $uid',
      createdAt: DateTime(2024),
      lastUsedAt: DateTime(2024),
    );

/// Only the methods [AccountsProvider] uses; anything else throws.
class FakeAuthService extends Fake implements AuthService {
  List<StoredAccount> stored = [];
  StoredAccount? active;
  String? currentUid;
  AccountSwitchResponse switchResponse =
      AccountSwitchResponse(result: AccountSwitchResult.success);
  Object? loadError;
  UserCredential? signInResult;
  Object? signInError;
  final removed = <String>[];

  @override
  User? get currentUser => null;

  @override
  Future<List<StoredAccount>> getAllStoredAccounts() async {
    if (loadError != null) throw loadError!;
    return stored;
  }

  @override
  Future<StoredAccount?> getActiveStoredAccount() async => active;

  @override
  Future<AccountSwitchResponse> switchToAccount(String uid) async =>
      switchResponse;

  @override
  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
    bool addToStorage = true,
    String? accountLabel,
  }) async {
    if (signInError != null) throw signInError!;
    return signInResult;
  }

  @override
  Future<void> removeStoredAccount(String uid) async {
    removed.add(uid);
    stored = stored.where((a) => a.uid != uid).toList();
  }
}

void main() {
  late FakeAuthService auth;
  late AccountsProvider provider;

  setUp(() {
    auth = FakeAuthService()..stored = [account('a'), account('b')];
    provider = AccountsProvider(auth);
  });

  group('load', () {
    test('selects the active account', () async {
      auth.active = account('b');
      expect(await provider.load(), isNull);
      expect(provider.accounts.length, 2);
      expect(provider.selectedIndex, 1);
      expect(provider.isLoading, isFalse);
    });

    test('falls back to the first account when none is active', () async {
      await provider.load();
      expect(provider.selectedIndex, 0);
    });

    test('selects nothing when there are no accounts', () async {
      auth.stored = [];
      await provider.load();
      expect(provider.selectedIndex, -1);
    });

    test('returns an error result and clears state on failure', () async {
      auth.loadError = Exception('boom');
      final result = await provider.load();
      expect(result?.outcome, AccountsOutcome.error);
      expect(provider.accounts, isEmpty);
      expect(provider.isLoading, isFalse);
    });
  });

  group('switchSelected', () {
    test('errors when there are no accounts', () async {
      auth.stored = [];
      await provider.load();
      final result = await provider.switchSelected();
      expect(result.outcome, AccountsOutcome.error);
    });

    test('succeeds and reports the account label', () async {
      await provider.load();
      final result = await provider.switchSelected();
      expect(result.outcome, AccountsOutcome.success);
      expect(result.message, 'Switched to Account a');
      expect(provider.isSwitching, isFalse);
    });

    test('asks for a password when the token expired', () async {
      auth.switchResponse =
          AccountSwitchResponse(result: AccountSwitchResult.tokenExpired);
      await provider.load();
      final result = await provider.switchSelected();
      expect(result.outcome, AccountsOutcome.needsPassword);
      expect(result.account?.uid, 'a');
      expect(provider.isSwitching, isFalse);
    });

    test('maps a network error to a friendly message', () async {
      auth.switchResponse =
          AccountSwitchResponse(result: AccountSwitchResult.networkError);
      await provider.load();
      final result = await provider.switchSelected();
      expect(result.outcome, AccountsOutcome.error);
      expect(result.message, contains('Network error'));
    });
  });

  test('reauthenticate reports failure when sign-in returns null', () async {
    await provider.load();
    final result = await provider.reauthenticate(account('a'), 'pw');
    expect(result.outcome, AccountsOutcome.error);
    expect(provider.isSwitching, isFalse);
  });

  // AuthService throws Firebase errors as plain strings, not exceptions.
  test('reauthenticate reports a wrong password', () async {
    auth.signInError = 'Wrong password provided for that user.';
    await provider.load();
    final result = await provider.reauthenticate(account('a'), 'wrong');
    expect(result.outcome, AccountsOutcome.error);
    expect(result.message, contains('Wrong password'));
    expect(provider.isSwitching, isFalse);
  });

  test('select ignores out-of-range indexes', () async {
    await provider.load();
    provider.select(5);
    expect(provider.selectedIndex, 0);
    provider.select(1);
    expect(provider.selectedIndex, 1);
  });

  test('remove deletes the account and reloads', () async {
    await provider.load();
    final result = await provider.remove(account('a'));
    expect(result.outcome, AccountsOutcome.success);
    expect(auth.removed, ['a']);
    expect(provider.accounts.map((a) => a.uid), ['b']);
  });
}
