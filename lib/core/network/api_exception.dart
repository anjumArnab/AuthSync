enum ApiErrorType {
  timeout,
  noConnection,
  unauthorized,
  forbidden,
  badStatus,
  parse,
  unknown,
}

/// Typed error thrown by [ApiClient] so callers don't deal with raw
/// http/dart:io exceptions.
class ApiException implements Exception {
  final ApiErrorType type;
  final String message;
  final int? statusCode;

  /// Short error code from the server body (e.g. `Unauthorized`), if any.
  final String? error;

  const ApiException(
    this.type,
    this.message, {
    this.statusCode,
    this.error,
  });

  @override
  String toString() => 'ApiException($type, $statusCode): $message';
}
