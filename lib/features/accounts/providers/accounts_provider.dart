import 'package:flutter/foundation.dart';
import '../../auth/data/auth_service.dart';
import '../data/multi_account_manager.dart';
import '../data/stored_account.dart';

enum AccountsOutcome { success, info, error, needsPassword }

/// Result of a user-triggered action, for the page to turn into UI feedback.
class AccountsActionResult {
  final AccountsOutcome outcome;
  final String? message;
  final StoredAccount? account;

  const AccountsActionResult(this.outcome, {this.message, this.account});
}

/// Holds the saved-accounts list and selection, and runs switch / remove /
/// re-authenticate actions. Dialogs and snack bars stay in the page.
class AccountsProvider extends ChangeNotifier {
  final AuthService _authService;

  AccountsProvider(this._authService);

  List<StoredAccount> _accounts = [];
  int _selectedIndex = -1;
  bool _isLoading = true;
  bool _isSwitching = false;
  bool _disposed = false;

  List<StoredAccount> get accounts => List.unmodifiable(_accounts);
  int get selectedIndex => _selectedIndex;
  bool get isLoading => _isLoading;
  bool get isSwitching => _isSwitching;

  /// Loads accounts and selects the active one (or the first).
  /// Returns an error result if loading failed, otherwise null.
  Future<AccountsActionResult?> load() async {
    _isLoading = true;
    _notify();
    try {
      final accounts = (await _authService.getAllStoredAccounts()).toList();
      final active = await _authService.getActiveStoredAccount();

      _accounts = accounts;
      var index =
          active == null ? -1 : accounts.indexWhere((a) => a.uid == active.uid);
      if (index == -1 && accounts.isNotEmpty) index = 0;
      _selectedIndex = index;
      return null;
    } catch (e) {
      _accounts = [];
      _selectedIndex = -1;
      return AccountsActionResult(
        AccountsOutcome.error,
        message: 'Failed to load accounts: $e',
      );
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  void select(int index) {
    if (index < 0 || index >= _accounts.length) return;
    _selectedIndex = index;
    _notify();
  }

  /// Switches to the selected account. Returns [AccountsOutcome.needsPassword]
  /// when the stored token is expired, so the page can ask for the password
  /// and call [reauthenticate].
  Future<AccountsActionResult> switchSelected() async {
    if (_accounts.isEmpty) {
      return const AccountsActionResult(
        AccountsOutcome.error,
        message: 'No accounts available',
      );
    }
    if (_selectedIndex < 0 || _selectedIndex >= _accounts.length) {
      return const AccountsActionResult(
        AccountsOutcome.error,
        message: 'Please select a valid account',
      );
    }

    final account = _accounts[_selectedIndex];
    if (_authService.currentUser?.uid == account.uid) {
      return const AccountsActionResult(
        AccountsOutcome.info,
        message: 'You are already signed in to this account',
      );
    }

    _isSwitching = true;
    _notify();
    try {
      final response = await _authService.switchToAccount(account.uid);

      switch (response.result) {
        case AccountSwitchResult.success:
          await load();
          return AccountsActionResult(
            AccountsOutcome.success,
            message: 'Switched to ${account.label}',
          );
        case AccountSwitchResult.tokenExpired:
        case AccountSwitchResult.tokenInvalid:
          return AccountsActionResult(
            AccountsOutcome.needsPassword,
            account: account,
          );
        case AccountSwitchResult.userNotFound:
          await load();
          return const AccountsActionResult(
            AccountsOutcome.error,
            message: 'Account not found. It may have been deleted.',
          );
        case AccountSwitchResult.networkError:
          return const AccountsActionResult(
            AccountsOutcome.error,
            message:
                'Network error. Please check your internet connection and try again.',
          );
        case AccountSwitchResult.unknownError:
          return AccountsActionResult(
            AccountsOutcome.error,
            message: response.message ?? 'Unknown error occurred',
          );
      }
    } catch (e) {
      return AccountsActionResult(
        AccountsOutcome.error,
        message: 'Failed to switch account: $e',
      );
    } finally {
      _isSwitching = false;
      _notify();
    }
  }

  /// Signs in again with [password] after the stored token expired.
  Future<AccountsActionResult> reauthenticate(
    StoredAccount account,
    String password,
  ) async {
    _isSwitching = true;
    _notify();
    try {
      final credential = await _authService.signInWithEmail(
        email: account.email,
        password: password,
        addToStorage: true,
        accountLabel: account.label,
      );
      if (credential == null) {
        return const AccountsActionResult(
          AccountsOutcome.error,
          message: 'Authentication failed',
        );
      }
      await load();
      return AccountsActionResult(
        AccountsOutcome.success,
        message: 'Switched to ${account.label}',
      );
    } on Exception catch (e) {
      return AccountsActionResult(
        AccountsOutcome.error,
        message: 'Authentication failed: $e',
      );
    } finally {
      _isSwitching = false;
      _notify();
    }
  }

  Future<AccountsActionResult> remove(StoredAccount account) async {
    try {
      await _authService.removeStoredAccount(account.uid);
      await load();
      return const AccountsActionResult(
        AccountsOutcome.success,
        message: 'Account removed successfully',
      );
    } catch (e) {
      return AccountsActionResult(
        AccountsOutcome.error,
        message: 'Failed to remove account: $e',
      );
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
