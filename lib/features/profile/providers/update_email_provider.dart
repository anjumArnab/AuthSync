import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../../auth/data/auth_service.dart';

class UpdateEmailProvider extends SafeNotifier {
  final AuthService _authService;

  UpdateEmailProvider(this._authService)
      : currentEmail = _authService.getCurrentUserEmail();

  /// The signed-in user's current email.
  final String? currentEmail;

  bool _isUpdating = false;
  bool get isUpdating => _isUpdating;

  /// Updates the email and sends a verification link to the new address.
  Future<ActionResult> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    if (newEmail.toLowerCase() == (currentEmail?.toLowerCase() ?? '')) {
      return const ActionResult.warning(
        'New email must be different from current email',
      );
    }

    _isUpdating = true;
    notify();
    try {
      await _authService.updateEmail(newEmail: newEmail, password: password);
      await _authService.sendEmailVerification();
      return const ActionResult.success('Email update requested');
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isUpdating = false;
      notify();
    }
  }
}
