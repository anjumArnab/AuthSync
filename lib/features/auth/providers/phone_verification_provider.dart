import '../../../shared/models/action_result.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

/// Phone-number step of phone sign-in: requests the SMS code.
class PhoneVerificationProvider extends SafeNotifier {
  final AuthService _authService;

  PhoneVerificationProvider(this._authService);

  bool _isSendingCode = false;
  String? _verificationId;

  bool get isSendingCode => _isSendingCode;

  /// Id of the last sent code, once [sendCode] succeeded.
  String? get verificationId => _verificationId;

  Future<ActionResult> sendCode(String phoneNumber) async {
    if (_isSendingCode) {
      return const ActionResult.warning('Already sending a code');
    }
    _isSendingCode = true;
    notify();
    try {
      _verificationId = await _authService.sendPhoneVerificationCode(
        phoneNumber,
      );
      return ActionResult.success('Code sent', data: _verificationId);
    } catch (e) {
      return ActionResult.fromError(e);
    } finally {
      _isSendingCode = false;
      notify();
    }
  }
}
