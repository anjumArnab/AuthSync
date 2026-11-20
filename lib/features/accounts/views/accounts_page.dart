// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/stored_account.dart';
import '../../../shared/widgets/snack_bar_helper.dart';
import '../../../shared/widgets/custom_button.dart';
import '../widgets/account_card.dart';
import '../../auth/data/auth_service.dart';
import '../providers/accounts_provider.dart';
import '../../auth/widgets/auth_field.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/routing/route_helper.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => sl<AccountsProvider>(),
      child: const _AccountsView(),
    );
  }
}

class _AccountsView extends StatefulWidget {
  const _AccountsView();

  @override
  State<_AccountsView> createState() => _AccountsViewState();
}

class _AccountsViewState extends State<_AccountsView> {
  @override
  void initState() {
    super.initState();
    // Load once the provider is available in the tree.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(context));
  }

  Future<void> _load(BuildContext context) async {
    final error = await context.read<AccountsProvider>().load();
    if (error != null && context.mounted) _show(context, error);
  }

  void _show(BuildContext context, AccountsActionResult result) {
    final message = result.message;
    if (message == null || !context.mounted) return;
    switch (result.outcome) {
      case AccountsOutcome.success:
      case AccountsOutcome.info:
        SnackBarHelper.success(context, message);
      case AccountsOutcome.error:
        SnackBarHelper.error(context, message);
      case AccountsOutcome.needsPassword:
        break;
    }
  }

  Future<void> _navigateToSignIn(BuildContext context) async {
    final provider = context.read<AccountsProvider>();
    final result = await RouteHelper.pushSignIn(context);

    // If a new account was added, reload the accounts list
    if (result == true) await provider.load();
  }

  Future<void> _switchAccount(BuildContext context) async {
    final provider = context.read<AccountsProvider>();
    var result = await provider.switchSelected();

    if (result.outcome == AccountsOutcome.needsPassword) {
      // Token expired: ask for the password to re-authenticate.
      if (!context.mounted) return;
      final password = await _showPasswordDialog(context, result.account!);
      if (password == null) return; // User cancelled
      result = await provider.reauthenticate(result.account!, password);
    }

    if (!context.mounted) return;
    _show(context, result);
    if (result.outcome == AccountsOutcome.success) {
      RouteHelper.back(context, true);
    }
  }

  Future<void> _removeAccount(
      BuildContext context, StoredAccount account) async {
    final provider = context.read<AccountsProvider>();
    final confirmed = await _showRemoveConfirmationDialog(context, account);
    if (!confirmed || !context.mounted) return;
    final result = await provider.remove(account);
    if (context.mounted) _show(context, result);
  }

  Future<bool> _showRemoveConfirmationDialog(
      BuildContext context, StoredAccount account) async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Remove Account'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Remove ${account.label} from saved accounts?'),
                  const SizedBox(height: 8),
                  Text(
                    account.email,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'This will not delete the account, only remove it from this device.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                  ),
                  child: const Text('Remove'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<String?> _showPasswordDialog(
      BuildContext context, StoredAccount account) async {
    final TextEditingController passwordController = TextEditingController();
    var isPasswordVisible = false;

    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Session Expired'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter password for ${account.label}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    account.email,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AuthField(
                    controller: passwordController,
                    obscureText: !isPasswordVisible,
                    hintText: '••••••••',
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      return null;
                    },
                    suffixIcon: IconButton(
                      icon: Icon(
                        isPasswordVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          isPasswordVisible = !isPasswordVisible;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your session expired. Please verify your password to continue.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange.shade700,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(null),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (passwordController.text.isNotEmpty) {
                      Navigator.of(dialogContext).pop(passwordController.text);
                    }
                  },
                  child: const Text('Confirm'),
                )
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accounts = context.watch<AccountsProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F5FF),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => RouteHelper.back(context),
        ),
        title: const Text(
          'Accounts',
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black),
            onPressed: accounts.isLoading ? null : () => _load(context),
          ),
        ],
      ),
      body: accounts.isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF6B73FF),
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  // Account List
                  Expanded(
                    child: accounts.accounts.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            itemCount: accounts.accounts.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final account = accounts.accounts[index];
                              return AccountCard(
                                account: account,
                                index: index,
                                isSelected: index == accounts.selectedIndex,
                                authService: sl<AuthService>(),
                                onTap: () => accounts.select(index),
                                onRemove: () =>
                                    _removeAccount(context, account),
                              );
                            },
                          ),
                  ),

                  const SizedBox(height: 16),

                  // Add Another Account Button
                  GestureDetector(
                    onTap: () => _navigateToSignIn(context),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.grey.shade300,
                          style: BorderStyle.solid,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add,
                            color: Colors.grey.shade600,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Add Another Account',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Switch Account Button
                  CustomButton(
                      label: accounts.isSwitching
                          ? 'Switching...'
                          : 'Switch Account',
                      onPressed: accounts.accounts.isEmpty ||
                              accounts.isSwitching ||
                              accounts.selectedIndex < 0
                          ? null
                          : () => _switchAccount(context)),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.account_circle_outlined,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No saved accounts',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add an account to get started',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }
}
