import 'dart:convert';
import 'dart:typed_data';
import 'package:authsync/core/network/api_client.dart';
import 'package:authsync/core/network/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the network: every request goes to [handler].
class FakeAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  FakeAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody respond(String body, int status) => ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

ApiClient clientFor(Future<ResponseBody> Function(RequestOptions) handler) {
  final dio = Dio()..httpClientAdapter = FakeAdapter(handler);
  return ApiClient(baseUrl: 'http://test', dio: dio);
}

void main() {
  test('get sends bearer token and decodes JSON', () async {
    late RequestOptions captured;
    final api = clientFor((options) async {
      captured = options;
      return respond(jsonEncode({'ok': true}), 200);
    });

    final data = await api.get('/ping', bearerToken: 'abc');

    expect(data, {'ok': true});
    expect(captured.uri.toString(), 'http://test/ping');
    expect(captured.headers['Authorization'], 'Bearer abc');
  });

  test('get appends query parameters', () async {
    late RequestOptions captured;
    final api = clientFor((options) async {
      captured = options;
      return respond('{}', 200);
    });

    await api.get('/x', queryParameters: {'a': 1});

    expect(captured.uri.toString(), 'http://test/x?a=1');
  });

  test('post sends the body as JSON', () async {
    late RequestOptions captured;
    final api = clientFor((options) async {
      captured = options;
      return respond('{}', 200);
    });

    await api.post('/x', body: {'uid': '1'});

    expect(captured.data, {'uid': '1'});
    expect(captured.headers['Content-Type'], contains('application/json'));
  });

  test('an empty body decodes to null', () async {
    final api = clientFor((_) async => respond('', 200));
    expect(await api.get('/x'), isNull);
  });

  test('401 maps to unauthorized with server error and message', () async {
    final api = clientFor((_) async => respond(
        jsonEncode({'error': 'Unauthorized', 'message': 'bad token'}), 401));

    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.unauthorized)
          .having((e) => e.error, 'error', 'Unauthorized')
          .having((e) => e.message, 'message', 'bad token')),
    );
  });

  test('403 maps to forbidden, 500 to badStatus', () async {
    expect(
      clientFor((_) async => respond('{}', 403)).get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.forbidden)),
    );
    expect(
      clientFor((_) async => respond('oops', 500)).get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.badStatus)
          .having((e) => e.statusCode, 'status', 500)),
    );
  });

  test('invalid JSON maps to parse error', () async {
    final api = clientFor((_) async => respond('not json', 200));
    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.parse)),
    );
  });

  test('connection failure maps to noConnection', () async {
    final api = clientFor((options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'down',
        ));
    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.noConnection)),
    );
  });

  test('timeouts map to timeout', () async {
    final api = clientFor((options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        ));
    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.timeout)),
    );
  });
}
