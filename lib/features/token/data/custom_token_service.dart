import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import 'custom_token_response.dart';
import 'user_profile_response.dart';

class CustomTokenService {
  final ApiClient _api;
  final FirebaseAuth _auth;

  CustomTokenService({ApiClient? apiClient, FirebaseAuth? auth})
      : _api = apiClient ?? ApiClient(baseUrl: ApiConstants.baseUrl),
        _auth = auth ?? FirebaseAuth.instance;

  // Generate custom token for a user
  Future<CustomTokenResponse> generateCustomToken(String uid) async {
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
  Future<UserProfileResponse> getUserProfile(String uid) async {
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
  Future<bool> checkServerHealth() async {
    try {
      await _api.get(ApiConstants.healthPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<String?> _freshIdToken() async {
    final user = _auth.currentUser;
    return user?.getIdToken(true);
  }

  String _errorLabel(ApiException e) => switch (e.type) {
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
