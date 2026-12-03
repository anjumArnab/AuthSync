import 'package:authsync/features/profile/providers/profile_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('profileNameFrom', () {
    test('prefers the display name', () {
      expect(profileNameFrom('a@b.com', 'Jane Doe'), 'Jane Doe');
    });

    test('prettifies the email local part', () {
      expect(profileNameFrom('john.smith_x@b.com', null), 'John Smith X');
      expect(profileNameFrom('jane-doe@b.com', ''), 'Jane Doe');
    });

    test('falls back to User', () {
      expect(profileNameFrom(null, null), 'User');
      expect(profileNameFrom('not-an-email', null), 'User');
    });
  });

  group('profileInitialsFrom', () {
    test('uses the first two letters, uppercased', () {
      expect(profileInitialsFrom('jane@b.com'), 'JA');
    });

    test('falls back to US', () {
      expect(profileInitialsFrom(null), 'US');
      expect(profileInitialsFrom('a'), 'US');
    });
  });
}
