import 'dart:convert';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'api_exception.dart';

/// Thin wrapper around `package:dio`: applies base URL, default headers and
/// timeout, attaches an optional bearer token, decodes JSON, and maps failures
/// to [ApiException].
class ApiClient {
  final Dio _dio;

  ApiClient({
    required String baseUrl,
    Duration timeout = ApiConstants.requestTimeout,
    Map<String, String> defaultHeaders = const {
      'Content-Type': 'application/json',
    },
    Dio? dio,
  }) : _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = timeout
      ..receiveTimeout = timeout
      ..headers.addAll(defaultHeaders)
      // Read the raw body so JSON parsing and empty bodies behave the same
      // for every response.
      ..responseType = ResponseType.plain;
  }

  String get baseUrl => _dio.options.baseUrl;

  /// GET [path] (relative to [baseUrl]) and return the decoded JSON body.
  Future<dynamic> get(
    String path, {
    String? bearerToken,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) {
    return _send(
      () => _dio.get<String>(
        path,
        queryParameters: queryParameters,
        options: _options(bearerToken, headers),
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
      () => _dio.post<String>(
        path,
        data: body,
        queryParameters: queryParameters,
        options: _options(bearerToken, headers),
      ),
    );
  }

  Options _options(String? bearerToken, Map<String, String>? extra) {
    return Options(
      headers: {
        if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
        ...?extra,
      },
    );
  }

  Future<dynamic> _send(Future<Response<String>> Function() request) async {
    final Response<String> response;
    try {
      response = await request();
    } on DioException catch (e) {
      throw _mapException(e);
    } catch (e) {
      throw ApiException(ApiErrorType.unknown, e.toString());
    }

    final body = response.data;
    if (body == null || body.isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException catch (e) {
      throw ApiException(ApiErrorType.parse, e.message);
    }
  }

  ApiException _mapException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(ApiErrorType.timeout, 'Request timed out');
      case DioExceptionType.badResponse:
        return _statusException(e.response!);
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
        return ApiException(ApiErrorType.unknown, e.message ?? e.type.name);
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return ApiException(
          ApiErrorType.noConnection,
          e.message ?? e.error?.toString() ?? 'No connection',
        );
    }
  }

  /// Builds an [ApiException] for a non-2xx response, reading the server's
  /// `{error, message}` body when present.
  ApiException _statusException(Response<dynamic> response) {
    String? error;
    String? message;
    try {
      final data = response.data;
      final body = data is String ? jsonDecode(data) : data;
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

  void dispose() => _dio.close();
}
