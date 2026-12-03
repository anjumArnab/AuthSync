import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:authsync/core/network/api_client.dart';
import 'package:authsync/core/network/api_exception.dart';

ApiClient clientFor(MockClientHandler handler) =>
    ApiClient(baseUrl: 'http://test', client: MockClient(handler));

void main() {
  test('get sends bearer token and decodes JSON', () async {
    late http.Request captured;
    final api = clientFor((req) async {
      captured = req;
      return http.Response(jsonEncode({'ok': true}), 200);
    });

    final data = await api.get('/ping', bearerToken: 'abc');

    expect(data, {'ok': true});
    expect(captured.url.toString(), 'http://test/ping');
    expect(captured.headers['Authorization'], 'Bearer abc');
  });

  test('post encodes body as JSON', () async {
    late http.Request captured;
    final api = clientFor((req) async {
      captured = req;
      return http.Response('{}', 200);
    });

    await api.post('/x', body: {'uid': '1'});

    expect(jsonDecode(captured.body), {'uid': '1'});
    expect(captured.headers['Content-Type'], contains('application/json'));
  });

  test('401 maps to unauthorized with server error and message', () async {
    final api = clientFor((_) async => http.Response(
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
      clientFor((_) async => http.Response('{}', 403)).get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.forbidden)),
    );
    expect(
      clientFor((_) async => http.Response('oops', 500)).get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.badStatus)
          .having((e) => e.statusCode, 'status', 500)),
    );
  });

  test('invalid JSON maps to parse error', () async {
    final api = clientFor((_) async => http.Response('not json', 200));
    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.parse)),
    );
  });

  test('client failure maps to noConnection', () async {
    final api = clientFor((_) async => throw http.ClientException('down'));
    expect(
      api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.type, 'type', ApiErrorType.noConnection)),
    );
  });
}
