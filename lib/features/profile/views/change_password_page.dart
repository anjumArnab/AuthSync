// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../auth/widgets/auth_field.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../providers/change_password_provider.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/routing/route_helper.dart';

class ChangePasswordPage extends StatelessWidget {
  const ChangePasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => sl<ChangePasswordProvider>(),
      child: const _ChangePasswordPageView(),
    );
  }
}

class _ChangePasswordPageView extends StatefulWidget {
  const _ChangePasswordPageView();

  @override
  State<_ChangePasswordPageView> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<_ChangePasswordPageView> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isCurrentPasswordVisible = false;
  bool _isNewPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  // Password validation requirements
  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false; // Add special character requirement

  @override
  void initState() {
    super.initState();
    _newPasswordController.addListener(_validatePassword);
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _validatePassword() {
    String password = _newPasswordController.text;
    setState(() {
      _hasMinLength = password.length >= 6; // Firebase minimum is 6
      _hasUppercase = password.contains(RegExp(r'[A-Z]'));
      _hasNumber = password.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
    });
  }

  bool get _isPasswordValid => _hasMinLength && _hasUppercase && _hasNumber;

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_isPasswordValid) {
      SnackBarHelper.warning(
          context, 'Please ensure your password meets all requirements');
      return;
    }

    final result = await context.read<ChangePasswordProvider>().changePassword(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        );

    if (!mounted) return;
    SnackBarHelper.result(context, result);
    // Navigate back after successful update
    if (result.isSuccess) RouteHelper.back(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChangePasswordProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F5FF),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed:
              provider.isUpdating ? null : () => RouteHelper.back(context),
        ),
        title: const Text(
          'Change Password',
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Current user info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFF7B68EE)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Changing password for: ${provider.currentEmail ?? 'Current user'}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Current Password
              AuthField(
                label: 'Current Password',
                controller: _currentPasswordController,
                obscureText: !_isCurrentPasswordVisible,
                hintText: '••••••••',
                suffixIcon: IconButton(
                  icon: Icon(
                    _isCurrentPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _isCurrentPasswordVisible = !_isCurrentPasswordVisible;
                    });
                  },
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your current password';
                  }
                  if (value.length < 6) {
                    return 'Current password is too short';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // New Password
              AuthField(
                label: 'New Password',
                controller: _newPasswordController,
                obscureText: !_isNewPasswordVisible,
                hintText: '••••••••',
                suffixIcon: IconButton(
                  icon: Icon(
                    _isNewPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _isNewPasswordVisible = !_isNewPasswordVisible;
                    });
                  },
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a new password';
                  }
                  if (value == _currentPasswordController.text) {
                    return 'New password must be different from current password';
                  }
                  if (!_isPasswordValid) {
                    return 'Password does not meet requirements';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // Confirm New Password
              AuthField(
                label: 'Confirm New Password',
                controller: _confirmPasswordController,
                obscureText: !_isConfirmPasswordVisible,
                hintText: '••••••••',
                suffixIcon: IconButton(
                  icon: Icon(
                    _isConfirmPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                    });
                  },
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm your new password';
                  }
                  if (value != _newPasswordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 32),

              // Password Requirements
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Password must contain:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildRequirement(
                      'At least 6 characters',
                      _hasMinLength,
                    ),
                    const SizedBox(height: 8),
                    _buildRequirement(
                      'One uppercase letter',
                      _hasUppercase,
                    ),
                    const SizedBox(height: 8),
                    _buildRequirement(
                      'One number',
                      _hasNumber,
                    ),
                    const SizedBox(height: 8),
                    _buildRequirement(
                      'One special character (recommended)',
                      _hasSpecialChar,
                      isOptional: true,
                    ),
                  ],
                ),
              ),

              // Loading indicator
              if (provider.isUpdating) ...[
                const SizedBox(height: 24),
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF7B68EE)),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Updating password...',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 40),

              // Update Password Button
              CustomButton(
                label: provider.isUpdating
                    ? 'Updating Password...'
                    : 'Update Password',
                onPressed: provider.isUpdating ? null : _updatePassword,
                isLoading: provider.isUpdating,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequirement(String text, bool isMet, {bool isOptional = false}) {
    return Row(
      children: [
        Icon(
          isMet
              ? Icons.check_circle
              : (isOptional
                  ? Icons.info_outline
                  : Icons.radio_button_unchecked),
          size: 18,
          color: isMet
              ? Colors.green
              : (isOptional ? Colors.blue : Colors.grey.shade400),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: isMet
                  ? Colors.green
                  : (isOptional ? Colors.blue : Colors.grey.shade600),
              fontWeight: isMet ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }
}
