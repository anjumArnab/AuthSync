import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../providers/sign_in_provider.dart';
import '../../../shared/models/action_result.dart';
import '../widgets/gradient_button.dart';
import '../widgets/auth_field.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/routing/route_helper.dart';

class SignInPage extends StatelessWidget {
  const SignInPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => sl<SignInProvider>(),
      child: const _SignInPageView(),
    );
  }
}

class _SignInPageView extends StatefulWidget {
  const _SignInPageView();

  @override
  State<_SignInPageView> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPageView> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>(); // Add form key
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    final result = await context.read<SignInProvider>().signInWithEmail(
          _emailController.text.trim(),
          _passwordController.text,
        );
    _handleResult(result);
  }

  Future<void> _signInWithGoogle() async {
    _handleResult(await context.read<SignInProvider>().signInWithGoogle());
  }

  Future<void> _signInWithFacebook() async {
    _handleResult(await context.read<SignInProvider>().signInWithFacebook());
  }

  /// Null means nothing to report (e.g. the user cancelled).
  void _handleResult(ActionResult? result) {
    if (result == null || !mounted) return;
    SnackBarHelper.result(context, result);
    if (result.isSuccess) RouteHelper.goProfile(context);
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<SignInProvider>().isLoading;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2D3748)),
          onPressed: () => RouteHelper.back(context),
        ),
        title: const Text(
          'Sign In',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Form(
          // Wrap with Form widget
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.of(context).size.height -
                    MediaQuery.of(context).padding.top -
                    kToolbarHeight -
                    48, // Account for padding
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),

                    // Email Field
                    AuthField(
                      label: 'Email',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      hintText: 'Enter your email',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email';
                        }
                        if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                            .hasMatch(value)) {
                          return 'Please enter a valid email';
                        }
                        return null;
                      },
                      onChanged: (value) {},
                    ),

                    const SizedBox(height: 20),

                    // Password Field
                    AuthField(
                      label: 'Password',
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      hintText: '••••••••',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }
                        return null;
                      },
                      suffixIcon: IconButton(
                        icon: Icon(
                          _isPasswordVisible
                              ? Icons.visibility
                              : Icons.visibility_off,
                          color: Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isPasswordVisible = !_isPasswordVisible;
                          });
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Forgot Password
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          RouteHelper.pushForgotPassword(context);
                        },
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF7B68EE),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Sign In Button
                    GradientButton(
                      label: isLoading ? 'Signing In...' : 'Sign In',
                      isEnabled: !isLoading,
                      onTap: isLoading ? null : _signIn,
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : null,
                    ),

                    const SizedBox(height: 32),

                    // Or Divider
                    const Row(
                      children: [
                        Expanded(child: Divider(color: Color(0xFFE5E7EB))),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'or',
                            style: TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: Color(0xFFE5E7EB))),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Social Login Buttons
                    _buildSocialButton(
                      icon: Icons.mail,
                      iconColor: const Color(0xFFEA4335),
                      text: 'Continue with Google',
                      onTap: () => _signInWithGoogle(),
                    ),

                    const SizedBox(height: 12),

                    _buildSocialButton(
                      icon: Icons.facebook,
                      iconColor: const Color(0xFF1877F2),
                      text: 'Continue with Facebook',
                      onTap: () => _signInWithFacebook(),
                    ),

                    const SizedBox(height: 12),

                    _buildSocialButton(
                      icon: Icons.phone_android,
                      iconColor: const Color(0xFF10B981),
                      text: 'Continue with Phone',
                      onTap: () => RouteHelper.pushPhoneVerification(context),
                    ),

                    // Flexible spacer that grows to push content to bottom
                    const Expanded(
                      child: SizedBox(height: 20),
                    ),

                    // Sign Up Link
                    Center(
                      child: RichText(
                        text: TextSpan(
                          text: "Don't have an account? ",
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 14,
                          ),
                          children: [
                            WidgetSpan(
                              child: GestureDetector(
                                onTap: () =>
                                    RouteHelper.pushCreateAccount(context),
                                child: const Text(
                                  'Sign Up',
                                  style: TextStyle(
                                    color: Color(0xFF7B68EE),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required Color iconColor,
    required String text,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFE5E7EB),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: iconColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 16,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Color(0xFF374151),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
