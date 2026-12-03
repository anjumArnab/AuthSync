import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../../auth/data/auth_service.dart';

class ChangePasswordProvider extends SafeNotifier {
  final AuthService _authService;

  ChangePasswordProvider(this._authService);

  /// The signed-in user's email, for display.
  String? get currentEmail => _authService.getCurrentUserEmail();

  bool _isUpdating = false;
  bool get isUpdating => _isUpdating;

  Future<ActionResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!_authService.isUserSignedIn()) {
      return const ActionResult.error('Please sign in to change your password');
    }

    _isUpdating = true;
    notify();
    try {
      await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return const ActionResult.success('Password updated successfully!');
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isUpdating = false;
      notify();
    }
  }
}
