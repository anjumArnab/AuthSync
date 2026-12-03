// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../../../core/di/service_locator.dart';
import '../providers/profile_provider.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => sl<ProfileProvider>()..load(),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  void _showSignOutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Sign Out'),
          content: const Text('Are you sure you want to sign out?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _signOut(context);
              },
              child: const Text(
                'Sign Out',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _signOut(BuildContext context) async {
    try {
      await context.read<ProfileProvider>().signOut();
      if (context.mounted) {
        SnackBarHelper.success(context, 'Signed out successfully');
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/sign-in',
          (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      if (context.mounted) {
        SnackBarHelper.error(context, 'Sign out failed: ${e.toString()}');
      }
    }
  }

  Future<void> _navigateToUpdateEmail(BuildContext context) async {
    final profile = context.read<ProfileProvider>();
    final result = await Navigator.pushNamed(context, '/update-email');

    // Refresh user data if email was updated
    if (result == true) profile.load();
  }

  void _navigateToChangePassword(BuildContext context) {
    Navigator.pushNamed(context, '/change-password');
  }

  void _navigateToEmailVerification(BuildContext context) {
    Navigator.pushNamed(context, '/verify-email');
  }

  Future<void> _navigateToMultipleAccounts(BuildContext context) async {
    final profile = context.read<ProfileProvider>();
    final result = await Navigator.pushNamed(context, '/account');

    // If account was switched, refresh the profile page
    if (result == true) profile.load();
  }

  void _navigateToDeleteAccount(BuildContext context) {
    Navigator.pushNamed(context, '/delete-account');
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5FF),
      body: SafeArea(
        child: profile.isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF6B73FF),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.of(context).size.height -
                        MediaQuery.of(context).padding.top -
                        40, // For padding
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        // Header with title
                        const Text(
                          'Profile',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Profile Avatar
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: const Color(0xFF6B73FF),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF6B73FF).withOpacity(0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              profile.initials,
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // User Name
                        Text(
                          profile.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),

                        const SizedBox(height: 8),

                        // User Email
                        Text(
                          profile.email,
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Menu Items Container
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMenuItem(
                                icon: Icons.email_outlined,
                                title: 'Update Email',
                                onTap: () => _navigateToUpdateEmail(context),
                              ),
                              _buildDivider(),
                              _buildMenuItem(
                                icon: Icons.lock_outline,
                                title: 'Change Password',
                                onTap: () => _navigateToChangePassword(context),
                              ),
                              _buildDivider(),
                              _buildMenuItem(
                                icon: Icons.verified_user_outlined,
                                title: 'Email Verification',
                                onTap: () =>
                                    _navigateToEmailVerification(context),
                              ),
                              _buildDivider(),
                              _buildMenuItem(
                                icon: Icons.people_outline,
                                title: 'Multiple Accounts',
                                onTap: () =>
                                    _navigateToMultipleAccounts(context),
                              ),
                              _buildDivider(),
                              _buildMenuItem(
                                icon: Icons.delete_outline,
                                title: 'Delete Account',
                                onTap: () => _navigateToDeleteAccount(context),
                                isDestructive: true,
                              ),
                            ],
                          ),
                        ),

                        // Flexible spacer
                        const Expanded(
                          child: SizedBox(height: 30),
                        ),

                        // Sign Out Button
                        GestureDetector(
                          onTap: () => _showSignOutDialog(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: const Text(
                              'Sign Out',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.red,
                              ),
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
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              Icon(
                icon,
                size: 24,
                color: isDestructive ? Colors.red : Colors.grey.shade600,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: isDestructive ? Colors.red : Colors.black,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 24,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      height: 1,
      color: Colors.grey.shade200,
    );
  }
}
