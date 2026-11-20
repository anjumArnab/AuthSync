import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../../auth/data/auth_service.dart';

class DeleteAccountProvider extends SafeNotifier {
  final AuthService _authService;

  DeleteAccountProvider(this._authService);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<ActionResult> deleteAccount(String password) async {
    _isLoading = true;
    notify();
    try {
      await _authService.deleteAccount(password: password);
      return const ActionResult.success('Account deleted successfully');
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isLoading = false;
      notify();
    }
  }
}
