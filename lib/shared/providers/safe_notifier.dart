import 'package:flutter/foundation.dart';

/// [ChangeNotifier] that ignores notifications after dispose, so async work
/// finishing after the screen is gone can't throw.
abstract class SafeNotifier extends ChangeNotifier {
  bool _disposed = false;

  @protected
  bool get isDisposed => _disposed;

  @protected
  void notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
