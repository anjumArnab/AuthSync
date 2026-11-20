import 'package:authsync/features/auth/data/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeUser extends Fake implements User {
  @override
  final String? displayName;
  @override
  final String? email;

  FakeUser({this.displayName, this.email});
}

class FakeCredential extends Fake implements UserCredential {
  @override
  final User? user;

  FakeCredential(this.user);
}

/// Configurable stand-in for [AuthService]; unconfigured methods throw.
class FakeAuthService extends Fake implements AuthService {
  UserCredential? credential;
  Object? error;
  bool signedIn = true;
  String? email = 'me@example.com';
  bool emailVerified = false;
  String verificationId = 'verification-1';
  final calls = <String>[];

  void _maybeThrow() {
    if (error != null) throw error!;
  }

  @override
  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
    bool addToStorage = true,
    String? accountLabel,
  }) async {
    calls.add('signInWithEmail');
    _maybeThrow();
    return credential;
  }

  @override
  Future<UserCredential?> signInWithGoogle({
    bool addToStorage = true,
    String? accountLabel,
  }) async {
    _maybeThrow();
    return credential;
  }

  @override
  Future<UserCredential?> signInWithPhoneCredential({
    required String verificationId,
    required String smsCode,
    bool addToStorage = true,
    String? accountLabel,
  }) async {
    calls.add('signInWithPhoneCredential:$smsCode');
    _maybeThrow();
    return credential;
  }

  @override
  Future<String> sendPhoneVerificationCode(String phoneNumber) async {
    calls.add('sendPhoneVerificationCode:$phoneNumber');
    _maybeThrow();
    return verificationId;
  }

  @override
  Future<UserCredential?> createAccount({
    required String email,
    required String password,
    String? displayName,
    bool addToStorage = true,
    String? accountLabel,
  }) async {
    calls.add('createAccount');
    _maybeThrow();
    return credential;
  }

  @override
  Future<void> sendEmailVerification() async {
    calls.add('sendEmailVerification');
    _maybeThrow();
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    calls.add('sendPasswordResetEmail');
    _maybeThrow();
  }

  @override
  Future<bool> isEmailVerified() async {
    _maybeThrow();
    return emailVerified;
  }

  @override
  bool isUserSignedIn() => signedIn;

  @override
  String? getCurrentUserEmail() => email;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    calls.add('changePassword');
    _maybeThrow();
  }

  @override
  Future<void> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    calls.add('updateEmail');
    _maybeThrow();
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    calls.add('deleteAccount');
    _maybeThrow();
  }
}
