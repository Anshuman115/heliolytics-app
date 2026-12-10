import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';

const _key = '4a9f22b1c0d38e7f5a162c9b44de10f2';

void main() {
  group('issue', () {
    test('accepts a 32-character hex key in either case', () {
      expect(AuthKeyValidator.issue(_key), isNull);
      expect(AuthKeyValidator.issue(_key.toUpperCase()), isNull);
      expect(AuthKeyValidator.issue('  $_key  '), isNull);
    });

    test('reports a wrong length before looking at the characters', () {
      expect(
        AuthKeyValidator.issue('4a9f22b1c0d38e7f5a162c9b44de'),
        AuthKeyIssue.wrongLength,
      );
      expect(AuthKeyValidator.issue(''), AuthKeyIssue.wrongLength);
      expect(AuthKeyValidator.issue('${_key}00'), AuthKeyIssue.wrongLength);
    });

    test('reports non-hex characters at the right length', () {
      expect(
        AuthKeyValidator.issue('4a9f22b1c0d38e7f5a162c9b44deg7z9'),
        AuthKeyIssue.notHex,
      );
      expect(
        AuthKeyValidator.issue('4a9f22b1c0d38e7f5a162c9b44de10g2'),
        AuthKeyIssue.notHex,
      );
    });
  });

  group('validate', () {
    test('maps each issue to a message the old screen can show', () {
      expect(AuthKeyValidator.validate(_key), isNull);
      expect(
        AuthKeyValidator.validate('4a9f22b1c0d38e7f5a162c9b44de'),
        contains('32'),
      );
      expect(
        AuthKeyValidator.validate('4a9f22b1c0d38e7f5a162c9b44de10g2'),
        contains('hex'),
      );
    });
  });

  test('toBytes reads the normalized key as 16 bytes', () {
    expect(AuthKeyValidator.toBytes(_key.toUpperCase()), [
      0x4a,
      0x9f,
      0x22,
      0xb1,
      0xc0,
      0xd3,
      0x8e,
      0x7f,
      0x5a,
      0x16,
      0x2c,
      0x9b,
      0x44,
      0xde,
      0x10,
      0xf2,
    ]);
    expect(() => AuthKeyValidator.toBytes('nope'), throwsFormatException);
  });
}
