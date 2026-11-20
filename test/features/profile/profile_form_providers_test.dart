import 'package:authsync/features/profile/providers/change_password_provider.dart';
import 'package:authsync/features/profile/providers/delete_account_provider.dart';
import 'package:authsync/features/profile/providers/update_email_provider.dart';
import 'package:authsync/shared/models/action_result.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_auth_service.dart';

void main() {
  late FakeAuthService auth;

  setUp(() => auth = FakeAuthService());

  group('ChangePasswordProvider', () {
    test('changes the password', () async {
      final provider = ChangePasswordProvider(auth);
      final result = await provider.changePassword(
        currentPassword: 'old',
        newPassword: 'New1pass',
      );
      expect(result.isSuccess, isTrue);
      expect(auth.calls, ['changePassword']);
      expect(provider.isUpdating, isFalse);
    });

    test('refuses when nobody is signed in', () async {
      auth.signedIn = false;
      final result = await ChangePasswordProvider(auth).changePassword(
        currentPassword: 'old',
        newPassword: 'New1pass',
      );
      expect(result.status, ActionStatus.error);
      expect(auth.calls, isEmpty);
    });

    test('reports service errors', () async {
      auth.error = 'Wrong password provided for that user.';
      final result = await ChangePasswordProvider(auth).changePassword(
        currentPassword: 'bad',
        newPassword: 'New1pass',
      );
      expect(result.message, 'Wrong password provided for that user.');
    });
  });

  group('UpdateEmailProvider', () {
    test('warns when the new email equals the current one', () async {
      final result = await UpdateEmailProvider(auth).updateEmail(
        newEmail: 'ME@example.com',
        password: 'pw',
      );
      expect(result.status, ActionStatus.warning);
      expect(auth.calls, isEmpty);
    });

    test('updates the email and sends a verification link', () async {
      final result = await UpdateEmailProvider(auth).updateEmail(
        newEmail: 'new@example.com',
        password: 'pw',
      );
      expect(result.isSuccess, isTrue);
      expect(auth.calls, ['updateEmail', 'sendEmailVerification']);
    });

    test('exposes the current email', () {
      expect(UpdateEmailProvider(auth).currentEmail, 'me@example.com');
    });
  });

  group('DeleteAccountProvider', () {
    test('deletes the account', () async {
      final result = await DeleteAccountProvider(auth).deleteAccount('pw');
      expect(result.isSuccess, isTrue);
      expect(auth.calls, ['deleteAccount']);
    });

    test('reports errors and clears the loading flag', () async {
      auth.error = Exception('requires-recent-login');
      final provider = DeleteAccountProvider(auth);
      final result = await provider.deleteAccount('pw');
      expect(result.status, ActionStatus.error);
      expect(result.message, 'requires-recent-login');
      expect(provider.isLoading, isFalse);
    });
  });
}
