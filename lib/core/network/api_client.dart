import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import 'api_exception.dart';

/// Thin wrapper around `package:http`: applies base URL, default headers and
/// timeout, attaches an optional bearer token, decodes JSON, and maps failures
/// to [ApiException].
class ApiClient {
  final String baseUrl;
  final Duration timeout;
  final Map<String, String> defaultHeaders;
  final http.Client _client;

  ApiClient({
    required this.baseUrl,
    this.timeout = ApiConstants.requestTimeout,
    this.defaultHeaders = const {'Content-Type': 'application/json'},
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// GET [path] (relative to [baseUrl]) and return the decoded JSON body.
  Future<dynamic> get(
    String path, {
    String? bearerToken,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) {
    return _send(
      () => _client.get(
        _uri(path, queryParameters),
        headers: _headers(bearerToken, headers),
      ),
    );
  }

  /// POST [body] as JSON to [path] and return the decoded JSON response.
  Future<dynamic> post(
    String path, {
    Object? body,
    String? bearerToken,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) {
    return _send(
      () => _client.post(
        _uri(path, queryParameters),
        headers: _headers(bearerToken, headers),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Map<String, String> _headers(
      String? bearerToken, Map<String, String>? extra) {
    return {
      ...defaultHeaders,
      if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
      ...?extra,
    };
  }

  Uri _uri(String path, Map<String, dynamic>? query) {
    final uri = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: query.map((k, v) => MapEntry(k, v.toString())),
    );
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(ApiErrorType.timeout, 'Request timed out');
    } on http.ClientException catch (e) {
      throw ApiException(ApiErrorType.noConnection, e.message);
    } catch (e) {
      // Covers SocketException (dart:io is unavailable on web).
      throw ApiException(ApiErrorType.noConnection, e.toString());
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _statusException(response);
    }

    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException catch (e) {
      throw ApiException(ApiErrorType.parse, e.message);
    }
  }

  /// Builds an [ApiException] for a non-2xx response, reading the server's
  /// `{error, message}` body when present.
  ApiException _statusException(http.Response response) {
    String? error;
    String? message;
    try {
      final body = jsonDecode(response.body);
      if (body is Map) {
        error = body['error']?.toString();
        message = body['message']?.toString();
      }
    } catch (_) {
      // Non-JSON error body; fall back to defaults.
    }

    final code = response.statusCode;
    final type = switch (code) {
      401 => ApiErrorType.unauthorized,
      403 => ApiErrorType.forbidden,
      _ => ApiErrorType.badStatus,
    };
    return ApiException(
      type,
      message ?? 'Unexpected status code',
      statusCode: code,
      error: error,
    );
  }

  void dispose() => _client.close();
}
