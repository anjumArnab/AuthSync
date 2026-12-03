import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../shared/providers/safe_notifier.dart';
import '../data/auth_service.dart';

/// App-wide auth state: the current user, kept in sync with Firebase. The
/// router listens to it to redirect on sign-in and sign-out.
class AuthProvider extends SafeNotifier {
  final AuthService _authService;
  late final StreamSubscription<User?> _subscription;

  AuthProvider(this._authService) {
    _user = _authService.currentUser;
    _subscription = _authService.authStateChanges.listen((user) {
      _user = user;
      notify();
    });
  }

  User? _user;

  User? get user => _user;
  bool get isLoggedIn => _user != null;

  Future<void> signOut() => _authService.signOut();

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
