import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/custom_token_response.dart';
import '../models/user_profile_response.dart';

class CustomTokenService {
  static final ApiClient _api = ApiClient(baseUrl: ApiConstants.baseUrl);

  // Generate custom token for a user
  static Future<CustomTokenResponse> generateCustomToken(String uid) async {
    try {
      final idToken = await _freshIdToken();
      if (idToken == null) {
        return CustomTokenResponse(
          success: false,
          error: 'Unauthorized',
          message: 'User not authenticated',
        );
      }

      final data = await _api.post(
        ApiConstants.generateCustomTokenPath,
        body: {'uid': uid},
        bearerToken: idToken,
      );
      return CustomTokenResponse.fromJson(data as Map<String, dynamic>);
    } on ApiException catch (e) {
      return CustomTokenResponse(
        success: false,
        error: e.error ?? _errorLabel(e),
        message: e.message,
      );
    } catch (e) {
      return CustomTokenResponse(
        success: false,
        error: 'NetworkError',
        message: 'Network error: ${e.toString()}',
      );
    }
  }

  // Get user profile from server
  static Future<UserProfileResponse> getUserProfile(String uid) async {
    try {
      final idToken = await _freshIdToken();
      if (idToken == null) {
        return UserProfileResponse(
          success: false,
          error: 'Unauthorized',
          message: 'User not authenticated',
        );
      }

      final data = await _api.get(
        ApiConstants.userProfilePath(uid),
        bearerToken: idToken,
      );
      return UserProfileResponse.fromJson(data as Map<String, dynamic>);
    } on ApiException catch (e) {
      return UserProfileResponse(
        success: false,
        error: e.error ?? _errorLabel(e),
        message: e.message,
      );
    } catch (e) {
      return UserProfileResponse(
        success: false,
        error: 'NetworkError',
        message: 'Network error: ${e.toString()}',
      );
    }
  }

  // Check server health
  static Future<bool> checkServerHealth() async {
    try {
      await _api.get(ApiConstants.healthPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<String?> _freshIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    return user?.getIdToken(true);
  }

  static String _errorLabel(ApiException e) => switch (e.type) {
        ApiErrorType.timeout || ApiErrorType.noConnection => 'NetworkError',
        ApiErrorType.unauthorized => 'Unauthorized',
        ApiErrorType.forbidden => 'Forbidden',
        _ => 'Unknown error',
      };

  // Extract user information from custom token
  static Map<String, dynamic>? extractTokenPayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;

      final payload = base64Url.decode(base64Url.normalize(parts[1]));
      final payloadString = utf8.decode(payload);
      return json.decode(payloadString);
    } catch (e) {
      return null;
    }
  }

  // Check if token is likely expired (basic check based on 'exp' claim)
  static bool isTokenLikelyExpired(String token) {
    try {
      final payload = extractTokenPayload(token);
      if (payload == null || payload['exp'] == null) return true;

      final exp = payload['exp'] as int;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      // Consider token expired if it expires within 5 minutes
      return (exp - now) < 300;
    } catch (e) {
      return true;
    }
  }
}
