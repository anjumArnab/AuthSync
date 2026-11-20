import 'package:flutter/foundation.dart';
import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

class CreateAccountProvider extends SafeNotifier {
  final AuthService _authService;

  CreateAccountProvider(this._authService);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Creates the account and sends the verification email. Returns null if
  /// no account was created.
  Future<ActionResult?> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _isLoading = true;
    notify();
    try {
      final credential = await _authService.createAccount(
        email: email,
        password: password,
        displayName: displayName,
      );
      if (credential == null) return null;

      try {
        await _authService.sendEmailVerification();
      } catch (e) {
        // The account exists; the user can resend from the profile page.
        debugPrint('Email verification failed: $e');
      }
      return const ActionResult.success(
        'Account created successfully! Please check your email for verification.',
      );
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isLoading = false;
      notify();
    }
  }
}
