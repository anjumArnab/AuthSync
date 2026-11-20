import 'package:flutter/foundation.dart';

/// Endpoints and timeouts for the AuthSync server.
class ApiConstants {
  ApiConstants._();

  /// Override at build time: `--dart-define=API_BASE_URL=https://example.com`
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Server root. Defaults: Android emulator reaches the host machine via
  /// 10.0.2.2; web and other platforms use localhost.
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static const String healthPath = '/health';
  static const String generateCustomTokenPath = '/api/generateCustomToken';
  static String userProfilePath(String uid) =>
      '/api/userProfile/${Uri.encodeComponent(uid)}';

  static const Duration requestTimeout = Duration(seconds: 30);
}
