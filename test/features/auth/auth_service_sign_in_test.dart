import 'package:authsync/features/accounts/data/account_storage_service.dart';
import 'package:authsync/features/accounts/data/multi_account_manager.dart';
import 'package:authsync/features/accounts/data/stored_account.dart';
import 'package:authsync/features/auth/data/auth_service.dart';
import 'package:authsync/features/token/data/custom_token_response.dart';
import 'package:authsync/features/token/data/custom_token_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'a';
  @override
  String? get email => 'a@example.com';
  @override
  String? get displayName => 'Ada';
  @override
  String? get photoURL => null;
}

class _Credential extends Fake implements UserCredential {
  @override
  final User? user;

  _Credential(this.user);
}

class _FirebaseAuth extends Fake implements FirebaseAuth {
  User? _signedIn;

  @override
  User? get currentUser => _signedIn;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _signedIn = _User();
    return _Credential(_signedIn);
  }
}

/// Returns [token], or a failure when it is null (server unreachable).
class _TokenService extends Fake implements CustomTokenService {
  String? token = 'new-token';

  @override
  Future<CustomTokenResponse> generateCustomToken(String uid) async =>
      CustomTokenResponse(success: token != null, customToken: token);
}

void main() {
  late AccountStorageService storage;
  late _TokenService tokens;
  late AuthService auth;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    final firebase = _FirebaseAuth();
    storage = AccountStorageService();
    tokens = _TokenService();
    auth = AuthService(
      MultiAccountManager(
        storageService: storage,
        tokenService: tokens,
        auth: firebase,
      ),
      auth: firebase,
    );
  });

  Future<void> saveExpiredAccount() => storage.storeAccount(
        StoredAccount(
          uid: 'a',
          email: 'a@example.com',
          customToken: 'expired-token',
          label: 'Work',
          createdAt: DateTime(2024),
          lastUsedAt: DateTime(2024),
        ),
      );

  Future<void> signIn({String? label}) => auth.signInWithEmail(
        email: 'a@example.com',
        password: 'pw',
        accountLabel: label,
      );

  test('first sign-in saves the account with a token', () async {
    await signIn();

    final saved = (await storage.getAllAccounts()).single;
    expect(saved.customToken, 'new-token');
    expect(saved.label, 'a');
    expect(await storage.getActiveAccountUid(), 'a');
  });

  test('signing in again replaces the stored token', () async {
    await saveExpiredAccount();

    await signIn();

    final saved = (await storage.getAllAccounts()).single;
    expect(saved.customToken, 'new-token');
    expect(saved.displayName, 'Ada');
    expect(saved.label, 'Work');
    expect(saved.createdAt, DateTime(2024));
    expect(saved.lastUsedAt.isAfter(DateTime(2024)), isTrue);
    expect(await storage.getActiveAccountUid(), 'a');
  });

  test('a label passed at sign-in replaces the saved one', () async {
    await saveExpiredAccount();

    await signIn(label: 'Personal');

    expect((await storage.getAccount('a'))?.label, 'Personal');
  });

  test('a saved account stays active if no token can be fetched', () async {
    await saveExpiredAccount();
    tokens.token = null;

    await signIn();

    final saved = (await storage.getAllAccounts()).single;
    expect(saved.customToken, 'expired-token');
    expect(saved.displayName, 'Ada');
    expect(await storage.getActiveAccountUid(), 'a');
  });

  test('sign-in succeeds without saving if no token can be fetched', () async {
    tokens.token = null;

    await signIn();

    expect(await storage.getAllAccounts(), isEmpty);
    expect(await storage.getActiveAccountUid(), isNull);
  });
}
