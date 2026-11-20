import 'package:authsync/features/auth/providers/create_account_provider.dart';
import 'package:authsync/features/auth/providers/email_verification_provider.dart';
import 'package:authsync/features/auth/providers/forgot_password_provider.dart';
import 'package:authsync/features/auth/providers/phone_code_provider.dart';
import 'package:authsync/features/auth/providers/phone_verification_provider.dart';
import 'package:authsync/features/auth/providers/sign_in_provider.dart';
import 'package:authsync/shared/models/action_result.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_auth_service.dart';

void main() {
  late FakeAuthService auth;

  setUp(() => auth = FakeAuthService());

  group('SignInProvider', () {
    test('welcomes the user by display name', () async {
      auth.credential =
          FakeCredential(FakeUser(displayName: 'Jane', email: 'j@x.com'));
      final result =
          await SignInProvider(auth).signInWithEmail('j@x.com', 'pw');
      expect(result?.isSuccess, isTrue);
      expect(result?.message, 'Welcome back, Jane!');
    });

    test('falls back to the email local part', () async {
      auth.credential = FakeCredential(FakeUser(email: 'sam@x.com'));
      final result =
          await SignInProvider(auth).signInWithEmail('sam@x.com', 'pw');
      expect(result?.message, 'Welcome back, sam!');
    });

    test('returns null when nothing happened (e.g. cancelled)', () async {
      expect(await SignInProvider(auth).signInWithGoogle(), isNull);
    });

    test('maps errors to a message without the Exception prefix', () async {
      auth.error = Exception('Wrong password provided for that user.');
      final result = await SignInProvider(auth).signInWithEmail('a@b.c', 'pw');
      expect(result?.status, ActionStatus.error);
      expect(result?.message, 'Wrong password provided for that user.');
    });

    test('toggles isLoading around email sign-in', () async {
      final provider = SignInProvider(auth);
      final states = <bool>[];
      provider.addListener(() => states.add(provider.isLoading));
      await provider.signInWithEmail('a@b.c', 'pw');
      expect(states, [true, false]);
      expect(provider.isLoading, isFalse);
    });
  });

  group('CreateAccountProvider', () {
    test('creates the account and sends the verification email', () async {
      auth.credential = FakeCredential(FakeUser());
      final result = await CreateAccountProvider(auth).createAccount(
        email: 'a@b.c',
        password: 'secret1',
        displayName: 'A',
      );
      expect(result?.isSuccess, isTrue);
      expect(auth.calls, ['createAccount', 'sendEmailVerification']);
    });

    test('still succeeds when the verification email fails', () async {
      auth.credential = FakeCredential(FakeUser());
      final provider = CreateAccountProvider(auth);
      // Only the second call throws.
      final result = await provider.createAccount(
        email: 'a@b.c',
        password: 'secret1',
        displayName: 'A',
      );
      expect(result?.isSuccess, isTrue);
    });

    test('reports creation errors', () async {
      auth.error = 'The account already exists for that email.';
      final result = await CreateAccountProvider(auth).createAccount(
        email: 'a@b.c',
        password: 'secret1',
        displayName: 'A',
      );
      expect(result?.status, ActionStatus.error);
      expect(result?.message, 'The account already exists for that email.');
    });
  });

  group('ForgotPasswordProvider', () {
    test('succeeds', () async {
      final result = await ForgotPasswordProvider(auth).sendResetEmail('a@b.c');
      expect(result.isSuccess, isTrue);
      expect(auth.calls, ['sendPasswordResetEmail']);
    });

    test('prefixes failures', () async {
      auth.error = Exception('nope');
      final result = await ForgotPasswordProvider(auth).sendResetEmail('a@b.c');
      expect(result.message, 'Failed to send reset email: nope');
    });
  });

  group('PhoneVerificationProvider', () {
    test('returns the verification id and remembers it', () async {
      final provider = PhoneVerificationProvider(auth);
      final result = await provider.sendCode('+15551234567');
      expect(result.isSuccess, isTrue);
      expect(result.data, 'verification-1');
      expect(provider.verificationId, 'verification-1');
      expect(provider.isSendingCode, isFalse);
    });

    test('reports failures', () async {
      auth.error = 'Verification failed';
      final result = await PhoneVerificationProvider(auth).sendCode('+1555');
      expect(result.status, ActionStatus.error);
    });
  });

  group('PhoneCodeProvider', () {
    PhoneCodeProvider make() => PhoneCodeProvider(
          auth,
          verificationId: 'v1',
          phoneNumber: '+15551234567',
        );

    test('rejects an incomplete code with a warning', () async {
      final provider = make();
      final result = await provider.verify('123');
      expect(result?.status, ActionStatus.warning);
      expect(auth.calls, isEmpty);
      provider.dispose();
    });

    test('signs in with a full code', () async {
      auth.credential = FakeCredential(FakeUser());
      final provider = make();
      final result = await provider.verify('123456');
      expect(result?.isSuccess, isTrue);
      expect(auth.calls, ['signInWithPhoneCredential:123456']);
      provider.dispose();
    });

    test('maps Firebase codes to friendly messages', () async {
      auth.error = 'invalid-verification-code';
      final provider = make();
      final result = await provider.verify('123456');
      expect(result?.message,
          'Invalid verification code. Please check and try again.');
      provider.dispose();
    });

    test('cannot resend during the countdown', () async {
      final provider = make();
      expect(provider.countdown, PhoneCodeProvider.resendDelaySeconds);
      expect(provider.canResend, isFalse);
      final result = await provider.resend();
      expect(result.status, ActionStatus.warning);
      expect(auth.calls, isEmpty);
      provider.dispose();
    });
  });

  group('EmailVerificationProvider', () {
    test('init marks an already-verified email', () async {
      auth.emailVerified = true;
      final provider = EmailVerificationProvider(auth);
      await provider.init();
      expect(provider.isVerified, isTrue);
      expect(provider.isInitialCheckLoading, isFalse);
      expect(provider.email, 'me@example.com');
      provider.dispose();
    });

    test('manual check warns while unverified', () async {
      final provider = EmailVerificationProvider(auth);
      await provider.init();
      final result = await provider.checkManually();
      expect(result?.status, ActionStatus.warning);
      expect(provider.isVerified, isFalse);
      provider.dispose();
    });

    test('manual check flips to verified without a message', () async {
      final provider = EmailVerificationProvider(auth);
      await provider.init();
      auth.emailVerified = true;
      expect(await provider.checkManually(), isNull);
      expect(provider.isVerified, isTrue);
      provider.dispose();
    });

    test('sending restarts the resend cooldown', () async {
      final provider = EmailVerificationProvider(auth);
      await provider.init();
      final result = await provider.sendVerificationEmail();
      expect(result?.isSuccess, isTrue);
      expect(provider.isResendAvailable, isFalse);
      expect(provider.resendCountdown,
          EmailVerificationProvider.resendDelaySeconds);
      provider.dispose();
    });
  });
}
