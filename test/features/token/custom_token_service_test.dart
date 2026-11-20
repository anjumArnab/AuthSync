import 'dart:convert';
import 'package:authsync/features/token/data/custom_token_service.dart';
import 'package:flutter_test/flutter_test.dart';

String jwtWith(Map<String, dynamic> payload) {
  String enc(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
  return '${enc({'alg': 'none'})}.${enc(payload)}.sig';
}

int nowSeconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

void main() {
  group('isTokenLikelyExpired', () {
    test('false when it expires in over 5 minutes', () {
      final token = jwtWith({'exp': nowSeconds() + 3600});
      expect(CustomTokenService.isTokenLikelyExpired(token), isFalse);
    });

    test('true when it expires within 5 minutes', () {
      final token = jwtWith({'exp': nowSeconds() + 60});
      expect(CustomTokenService.isTokenLikelyExpired(token), isTrue);
    });

    test('true when already expired', () {
      final token = jwtWith({'exp': nowSeconds() - 10});
      expect(CustomTokenService.isTokenLikelyExpired(token), isTrue);
    });

    test('true for missing exp or malformed tokens', () {
      expect(CustomTokenService.isTokenLikelyExpired(jwtWith({})), isTrue);
      expect(CustomTokenService.isTokenLikelyExpired('nope'), isTrue);
      expect(CustomTokenService.isTokenLikelyExpired(''), isTrue);
    });
  });

  test('extractTokenPayload decodes the claims', () {
    final token = jwtWith({'uid': 'abc', 'exp': 1});
    expect(CustomTokenService.extractTokenPayload(token),
        {'uid': 'abc', 'exp': 1});
    expect(CustomTokenService.extractTokenPayload('a.b'), isNull);
  });
}
