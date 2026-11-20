import 'package:firebase_auth/firebase_auth.dart';
import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

/// Sign-in actions. Each returns null when there is nothing to report
/// (e.g. the user cancelled the Google / Facebook sheet).
class SignInProvider extends SafeNotifier {
  final AuthService _authService;

  SignInProvider(this._authService);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<ActionResult?> signInWithEmail(String email, String password) async {
    _isLoading = true;
    notify();
    try {
      final credential = await _authService.signInWithEmail(
        email: email,
        password: password,
      );
      return _welcome(credential);
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isLoading = false;
      notify();
    }
  }

  Future<ActionResult?> signInWithGoogle() async {
    try {
      return _welcome(await _authService.signInWithGoogle());
    } catch (e) {
      return ActionResult.fromError(e);
    }
  }

  Future<ActionResult?> signInWithFacebook() async {
    try {
      return _welcome(await _authService.signInWithFacebook());
    } catch (e) {
      return ActionResult.fromError(e);
    }
  }

  ActionResult? _welcome(UserCredential? credential) {
    if (credential == null) return null;
    final user = credential.user;
    final name = user?.displayName ?? user?.email?.split('@')[0] ?? 'User';
    return ActionResult.success('Welcome back, $name!');
  }
}
