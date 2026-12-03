import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

/// Email-verification status with a resend cooldown and background polling.
class EmailVerificationProvider extends SafeNotifier {
  static const int resendDelaySeconds = 60;
  static const Duration pollInterval = Duration(seconds: 3);

  final AuthService _authService;

  EmailVerificationProvider(this._authService)
      : email = _authService.getCurrentUserEmail();

  /// The signed-in user's email.
  final String? email;

  bool _isVerified = false;
  bool _isInitialCheckLoading = true;
  bool _isResendAvailable = false;
  bool _isChecking = false;
  bool _isSending = false;
  int _resendCountdown = resendDelaySeconds;
  Timer? _countdownTimer;
  Timer? _pollTimer;

  bool get isVerified => _isVerified;
  bool get isInitialCheckLoading => _isInitialCheckLoading;
  bool get isResendAvailable => _isResendAvailable;
  bool get isChecking => _isChecking;
  bool get isSending => _isSending;
  int get resendCountdown => _resendCountdown;

  /// Checks the current status; if unverified, starts the cooldown and polling.
  Future<void> init() async {
    try {
      _isVerified = await _authService.isEmailVerified();
    } catch (_) {
      _isVerified = false;
    }
    _isInitialCheckLoading = false;
    notify();
    if (!_isVerified) {
      _startCountdown();
      _startPolling();
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _isResendAvailable = false;
    _resendCountdown = resendDelaySeconds;
    notify();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 0) {
        _resendCountdown--;
      } else {
        _isResendAvailable = true;
        timer.cancel();
      }
      notify();
    });
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollInterval, (timer) async {
      try {
        if (await _authService.isEmailVerified()) {
          timer.cancel();
          _isVerified = true;
          notify();
        }
      } catch (e) {
        debugPrint('Error checking verification status: $e');
      }
    });
  }

  Future<ActionResult?> sendVerificationEmail() async {
    if (_isSending) return null;
    _isSending = true;
    notify();
    try {
      await _authService.sendEmailVerification();
      _startCountdown();
      return const ActionResult.success(
          'Verification email sent successfully!');
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isSending = false;
      notify();
    }
  }

  Future<ActionResult?> checkManually() async {
    if (_isChecking) return null;
    _isChecking = true;
    notify();
    try {
      final verified = await _authService.isEmailVerified();
      if (verified) {
        _isVerified = true;
        return null;
      }
      return const ActionResult.warning(
        'Email not verified yet. Please check your inbox.',
      );
    } catch (e) {
      return ActionResult.fromError(e, prefix: 'Error checking verification: ');
    } finally {
      _isChecking = false;
      notify();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }
}
