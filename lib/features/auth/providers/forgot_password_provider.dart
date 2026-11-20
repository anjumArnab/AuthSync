import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

class ForgotPasswordProvider extends SafeNotifier {
  final AuthService _authService;

  ForgotPasswordProvider(this._authService);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<ActionResult> sendResetEmail(String email) async {
    _isLoading = true;
    notify();
    try {
      await _authService.sendPasswordResetEmail(email: email);
      return const ActionResult.success('Reset link sent');
    } catch (e) {
      return ActionResult.fromError(e, prefix: 'Failed to send reset email: ');
    } finally {
      _isLoading = false;
      notify();
    }
  }
}
