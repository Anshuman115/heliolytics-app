import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

void main() {
  group('StrapAdvertisedTypes.fromReply', () {
    test('parses version, flag and the record types of a capture', () {
      final reply = _hex('10 00 01 02 00 03 00 01 00 13 01 48 00');

      final advertised = StrapAdvertisedTypes.fromReply(reply);

      expect(advertised, isNotNull);
      expect(advertised!.version, 2);
      expect(advertised.flag, 0x00);
      expect(advertised.types, [0x01, 0x13, 0x48]);
      expect(advertised.advertises(0x13), isTrue);
      expect(advertised.advertises(0x49), isFalse);
      expect(advertised.raw, same(reply));
    });

    test('a count of zero gives no types', () {
      final advertised = StrapAdvertisedTypes.fromReply(
        _hex('10 00 01 01 00 00 00'),
      );

      expect(advertised, isNotNull);
      expect(advertised!.version, 1);
      expect(advertised.types, isEmpty);
      expect(advertised.advertises(0x01), isFalse);
    });

    test('a reply with a different prefix is rejected', () {
      final reply = _hex('10 00 02 02 00 01 00 13 01');

      expect(StrapAdvertisedTypes.fromReply(reply), isNull);
    });

    test('a reply too short for its count is rejected', () {
      final reply = _hex('10 00 01 02 00 03 00 01 00 13 01');

      expect(StrapAdvertisedTypes.fromReply(reply), isNull);
    });

    test('keeps trailing bytes in raw and leaves the types alone', () {
      final advertised = StrapAdvertisedTypes.fromReply(
        _hex('10 00 01 02 00 02 00 01 00 48 00 99'),
      );

      expect(advertised, isNotNull);
      expect(advertised!.types, [0x01, 0x48]);
      expect(advertised.raw, hasLength(12));
      expect(advertised.raw.last, 0x99);
      expect(advertised.advertises(0x48), isTrue);
    });
  });
}
