import 'dart:async';
import 'package:flutter/foundation.dart';

/// Makes a [Stream] usable as GoRouter's `refreshListenable`: every event
/// triggers a redirect re-evaluation (e.g. on sign-in / sign-out).
class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _subscription;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
