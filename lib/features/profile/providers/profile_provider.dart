import 'package:flutter/foundation.dart';
import '../../auth/data/auth_service.dart';

/// Display name for the profile: the display name if set, otherwise a
/// prettified version of the email's local part.
String profileNameFrom(String? email, String? displayName) {
  if (displayName != null && displayName.isNotEmpty) return displayName;

  if (email != null && email.contains('@')) {
    return email
        .split('@')[0]
        .replaceAll(RegExp(r'[._-]'), ' ')
        .split(' ')
        .map((w) => w.isNotEmpty
            ? w[0].toUpperCase() + w.substring(1).toLowerCase()
            : '')
        .join(' ');
  }
  return 'User';
}

/// Two-letter avatar initials from the email, or `US` as a fallback.
String profileInitialsFrom(String? email) {
  if (email != null && email.length >= 2) {
    return email.substring(0, 2).toUpperCase();
  }
  return 'US';
}

class ProfileProvider extends ChangeNotifier {
  final AuthService _authService;

  ProfileProvider(this._authService);

  String _name = '';
  String _email = '';
  String _initials = 'US';
  bool _isLoading = true;
  bool _disposed = false;

  String get name => _name;
  String get email => _email;
  String get initials => _initials;
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    _notify();
    try {
      final email = _authService.getCurrentUserEmail();
      final displayName = _authService.getCurrentUserDisplayName();
      _email = email ?? '';
      _name = profileNameFrom(email, displayName);
      _initials = profileInitialsFrom(email);
    } catch (e) {
      debugPrint('Error loading user data: $e');
      _name = 'User';
      _email = '';
      _initials = 'US';
    }
    _isLoading = false;
    _notify();
  }

  Future<void> signOut() => _authService.signOut();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
