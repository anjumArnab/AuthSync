import 'dart:async';
import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

/// Code-entry step of phone sign-in: verification, resend and the resend
/// countdown.
class PhoneCodeProvider extends SafeNotifier {
  static const int resendDelaySeconds = 60;

  final AuthService _authService;
  final String verificationId;
  final String phoneNumber;

  PhoneCodeProvider(
    this._authService, {
    required this.verificationId,
    required this.phoneNumber,
  }) {
    _startCountdown();
  }

  int _countdown = resendDelaySeconds;
  Timer? _timer;
  bool _isVerifying = false;
  bool _isResending = false;

  int get countdown => _countdown;
  bool get isVerifying => _isVerifying;
  bool get isResending => _isResending;
  bool get canResend => _countdown == 0 && !_isResending;

  void _startCountdown() {
    _timer?.cancel();
    _countdown = resendDelaySeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        _countdown--;
        notify();
      }
      if (_countdown == 0) timer.cancel();
    });
  }

  /// Returns null if a verification is already running.
  Future<ActionResult?> verify(String code) async {
    if (_isVerifying) return null;
    if (code.length != 6) {
      return const ActionResult.warning(
        'Please enter the complete 6-digit code',
      );
    }

    _isVerifying = true;
    notify();
    try {
      final credential = await _authService.signInWithPhoneCredential(
        verificationId: verificationId,
        smsCode: code,
      );
      if (credential == null) {
        return const ActionResult.error(
            'Verification failed. Please try again.');
      }
      return const ActionResult.success(
        'You have successfully signed in with your phone number.',
      );
    } catch (e) {
      return ActionResult.error(friendlyError(e.toString()));
    } finally {
      _isVerifying = false;
      notify();
    }
  }

  /// Requests a new code. On success `data` holds the new verification id.
  Future<ActionResult> resend() async {
    if (!canResend) {
      return const ActionResult.warning(
          'Please wait before requesting a new code');
    }
    _isResending = true;
    notify();
    try {
      final newId = await _authService.sendPhoneVerificationCode(phoneNumber);
      return ActionResult.success('New verification code sent!', data: newId);
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isResending = false;
      notify();
    }
  }

  static String friendlyError(String error) {
    if (error.contains('invalid-verification-code')) {
      return 'Invalid verification code. Please check and try again.';
    } else if (error.contains('session-expired')) {
      return 'Verification session expired. Please request a new code.';
    } else if (error.contains('too-many-requests')) {
      return 'Too many attempts. Please try again later.';
    }
    return 'Verification failed. Please try again.';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
