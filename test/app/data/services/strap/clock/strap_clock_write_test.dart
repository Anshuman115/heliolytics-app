import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/clock/strap_clock_write.dart';

void main() {
  group('encodeStrapClockWrite', () {
    // 2026-06-21 is a Sunday. 2026 = 0x07EA so little endian is EA 07, month
    // 06, day 15, hour 0B, minute 10, second 2A, weekday 00, 500 ms / 4 = 125
    // = 7D, DST 00, tz 22 = 16. Command byte is 05.
    test('encodes a Sunday with no DST', () {
      final out = encodeStrapClockWrite(
        DateTime(2026, 6, 21, 11, 16, 42, 500),
        tzQuarterHours: 22,
        dst: false,
      );
      expect(
        out,
        Uint8List.fromList([
          0x05, 0xEA, 0x07, 0x06, 0x15, 0x0B,
          0x10, 0x2A, 0x00, 0x7D, 0x00, 0x16, //
        ]),
      );
    });

    test('sets the DST byte to 0x08 when dst is true', () {
      final out = encodeStrapClockWrite(
        DateTime(2026, 6, 21, 11, 16, 42, 500),
        tzQuarterHours: 22,
        dst: true,
      );
      expect(out[10], 0x08);
    });

    test('encodes a negative time zone as a signed byte', () {
      final out = encodeStrapClockWrite(
        DateTime(2026, 6, 21, 11, 16, 42, 500),
        tzQuarterHours: -20,
        dst: false,
      );
      expect(out[11], 0xEC);
    });

    test('encodes Saturday as weekday 6', () {
      final out = encodeStrapClockWrite(
        DateTime(2026, 6, 20, 12, 0, 0),
        tzQuarterHours: 0,
        dst: false,
      );
      expect(out[8], 6);
    });
  });

  group('isClockSetReply', () {
    test('accepts exactly 06 01', () {
      expect(isClockSetReply(Uint8List.fromList([0x06, 0x01])), isTrue);
    });

    test('rejects 06 02', () {
      expect(isClockSetReply(Uint8List.fromList([0x06, 0x02])), isFalse);
    });

    test('rejects 06 01 00', () {
      expect(isClockSetReply(Uint8List.fromList([0x06, 0x01, 0x00])), isFalse);
    });

    test('rejects an empty reply', () {
      expect(isClockSetReply(Uint8List(0)), isFalse);
    });
  });
}
