// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../../../shared/widgets/custom_button.dart';
import '../providers/email_verification_provider.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/routing/route_helper.dart';

class EmailVerificationPage extends StatelessWidget {
  const EmailVerificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => sl<EmailVerificationProvider>()..init(),
      child: const _EmailVerificationPageView(),
    );
  }
}

class _EmailVerificationPageView extends StatefulWidget {
  const _EmailVerificationPageView();

  @override
  State<_EmailVerificationPageView> createState() =>
      _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<_EmailVerificationPageView> {
  Future<void> _sendVerificationEmail() async {
    final result =
        await context.read<EmailVerificationProvider>().sendVerificationEmail();
    if (result != null && mounted) SnackBarHelper.result(context, result);
  }

  Future<void> _checkVerificationManually() async {
    final result =
        await context.read<EmailVerificationProvider>().checkManually();
    if (result != null && mounted) SnackBarHelper.result(context, result);
  }

  @override
  Widget build(BuildContext context) {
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
          'Email Verification',
          style: TextStyle(
              color: Colors.black, fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top -
                  kToolbarHeight -
                  48, // For padding and app bar
            ),
            child: IntrinsicHeight(child: _buildContent()),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final v = context.watch<EmailVerificationProvider>();
    if (v.isInitialCheckLoading) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF10B981)),
          SizedBox(height: 16),
          Text('Checking verification status...',
              style: TextStyle(color: Colors.grey, fontSize: 16)),
        ],
      );
    }

    final isVerified = v.isVerified;
    final iconData =
        isVerified ? Icons.check_circle_outline : Icons.email_outlined;
    final iconColor = isVerified ? Colors.green : Colors.green;
    final title = isVerified ? 'Email Verified!' : 'Verify Your Email';
    final titleColor = isVerified ? Colors.green : Colors.black87;
    final description = isVerified
        ? 'Your email has been successfully verified. You can now access all features of your account.'
        : 'Please verify your email address to access all features of your account.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 20),
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(iconData, size: 60, color: iconColor),
        ),
        const SizedBox(height: 32),
        Text(title,
            style: TextStyle(
                fontSize: 24, fontWeight: FontWeight.bold, color: titleColor)),
        const SizedBox(height: 16),
        Text(description,
            textAlign: TextAlign.center,
            style:
                const TextStyle(color: Colors.grey, fontSize: 16, height: 1.4)),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isVerified
                ? Colors.green.withOpacity(0.1)
                : Colors.grey.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color:
                    isVerified ? Colors.green.shade200 : Colors.grey.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isVerified) ...[
                const Icon(Icons.check_circle, color: Colors.green, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  v.email ?? 'No email found',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: isVerified ? Colors.green : Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        if (isVerified)
          CustomButton(
              label: 'Continue',
              onPressed: () => RouteHelper.back(context),
              backgroundColor: const Color(0xFF10B981))
        else ...[
          CustomButton(
            label: v.isSending ? 'Sending...' : 'Send Verification Email',
            onPressed: v.isResendAvailable && !v.isSending
                ? _sendVerificationEmail
                : null,
            backgroundColor: const Color(0xFF6366F1),
            isEnabled: v.isResendAvailable && !v.isSending,
            isLoading: v.isSending,
          ),
          const SizedBox(height: 16),
          CustomButton(
            label: v.isChecking ? 'Checking...' : 'I\'ve Verified My Email',
            onPressed: v.isChecking ? null : _checkVerificationManually,
            backgroundColor: const Color(0xFF10B981),
            isLoading: v.isChecking,
          ),
          const SizedBox(height: 16),
          Text(
            v.isResendAvailable
                ? 'Send verification email available'
                : 'Send verification email available in ${v.resendCountdown}s',
            style: TextStyle(
              color: v.isResendAvailable
                  ? Colors.green.shade600
                  : Colors.grey[600],
              fontSize: 14,
              fontWeight:
                  v.isResendAvailable ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ],
      ],
    );
  }
}
