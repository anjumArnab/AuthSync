// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../../../shared/widgets/custom_button.dart';
import '../data/auth_service.dart';
import '../providers/phone_code_provider.dart';
import '../../../shared/models/action_result.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/routing/route_helper.dart';

class PhoneVerificationCodePage extends StatelessWidget {
  final String verificationId;
  final String phoneNumber;

  const PhoneVerificationCodePage({
    super.key,
    required this.verificationId,
    required this.phoneNumber,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PhoneCodeProvider(
        sl<AuthService>(),
        verificationId: verificationId,
        phoneNumber: phoneNumber,
      ),
      child: const _PhoneVerificationCodeView(),
    );
  }
}

class _PhoneVerificationCodeView extends StatefulWidget {
  const _PhoneVerificationCodeView();

  @override
  State<_PhoneVerificationCodeView> createState() =>
      _PhoneVerificationCodeViewState();
}

class _PhoneVerificationCodeViewState
    extends State<_PhoneVerificationCodeView> {
  final List<TextEditingController> _controllers =
      List.generate(6, (index) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (index) => FocusNode());

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    }

    // Check if all fields are filled
    bool allFilled =
        _controllers.every((controller) => controller.text.isNotEmpty);
    if (allFilled) {
      // Auto verify when all fields are filled
      _verifyCode();
    }
  }

  void _onKeyPressed(RawKeyEvent event, int index) {
    if (event is RawKeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.backspace) {
        if (_controllers[index].text.isEmpty && index > 0) {
          _focusNodes[index - 1].requestFocus();
          _controllers[index - 1].clear();
        }
      }
    }
  }

  Future<void> _verifyCode() async {
    final code = _controllers.map((controller) => controller.text).join();
    final result = await context.read<PhoneCodeProvider>().verify(code);
    if (result == null || !mounted) return;

    if (result.isSuccess) {
      _showSuccessDialog('Phone Sign In Successful', result.message);
      return;
    }
    if (result.status == ActionStatus.error) {
      // Clear the input fields for retry
      _clearCodeFields();
    }
    SnackBarHelper.result(context, result);
  }

  Future<void> _resendCode() async {
    final provider = context.read<PhoneCodeProvider>();
    final phoneNumber = provider.phoneNumber;
    final result = await provider.resend();
    if (!mounted) return;

    if (result.isSuccess) {
      // Fresh screen (and countdown) for the new verification id.
      RouteHelper.replaceWithPhoneVerificationCode(
        context,
        PhoneVerificationArgs(
          verificationId: result.data!,
          phoneNumber: phoneNumber,
        ),
      );
    }
    SnackBarHelper.result(context, result);
  }

  void _clearCodeFields() {
    for (var controller in _controllers) {
      controller.clear();
    }
    _focusNodes[0].requestFocus();
  }

  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 28),
              const SizedBox(width: 8),
              Text(title),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                RouteHelper.back(this.context); // Go back to previous page
                // Optionally navigate to home/main page
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PhoneCodeProvider>();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => RouteHelper.back(context),
        ),
        title: const Text(
          'Phone Sign In',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Title
            const Text(
              'Enter Code',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 40),

            // Phone icon in circle
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phone_android,
                size: 40,
                color: Colors.green,
              ),
            ),

            const SizedBox(height: 40),

            // Description text
            const Text(
              'We sent a 6-digit code to',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 8),

            // Phone number
            Text(
              state.phoneNumber,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 40),

            // Code input fields
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(6, (index) {
                return SizedBox(
                  width: 45,
                  height: 55,
                  child: RawKeyboardListener(
                    focusNode: FocusNode(),
                    onKey: (event) => _onKeyPressed(event, index),
                    child: TextFormField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      maxLength: 1,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Colors.blue,
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 1,
                          ),
                        ),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      onChanged: (value) => _onChanged(value, index),
                      onTap: () {
                        _controllers[index].selection =
                            TextSelection.fromPosition(
                          TextPosition(offset: _controllers[index].text.length),
                        );
                      },
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 40),

            // Verify button
            CustomButton(
              label: state.isVerifying ? 'Verifying...' : 'Verify Code',
              onPressed: state.isVerifying ? null : _verifyCode,
              isLoading: state.isVerifying,
            ),

            const SizedBox(height: 24),

            // Resend code text
            GestureDetector(
              onTap: (state.countdown == 0 && !state.isResending)
                  ? _resendCode
                  : null,
              child: state.isResending
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.blue.shade600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Sending new code...',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      state.countdown > 0
                          ? "Didn't receive code? Resend in 0:${state.countdown.toString().padLeft(2, '0')}"
                          : "Didn't receive code? Resend",
                      style: TextStyle(
                        fontSize: 14,
                        color: state.countdown > 0 ? Colors.grey : Colors.blue,
                        fontWeight: state.countdown == 0
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
            ),

            const SizedBox(height: 32),

            // Help text
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 20,
                    color: Colors.blue.shade700,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'The verification code will expire in 10 minutes. Make sure to enter it correctly.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),
          ],
        ),
      ),
    );
  }
}
