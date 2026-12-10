import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_feature_bits.dart';

void main() {
  test('a single reported group reads its bits lowest first', () {
    final bits = StrapFeatureBits.fromBlob(
      Uint8List.fromList([0x01, 0x02, 0x03, 0x08, 0x00, 0x04]),
    );

    expect(bits, isNotNull);
    expect(bits!.version, 1);
    expect(bits.mask, 0x02);
    expect(bits.hasGroup(2), isTrue);
    expect(bits.bit(2, 3), isTrue);
    expect(bits.bit(2, 4), isFalse);
    expect(bits.bit(2, 18), isTrue);
    expect(bits.bit(2, 100), isFalse);
    expect(bits.bit(1, 0), isNull);
  });

  test('group 4 entry 0 is the activity record size', () {
    final bits = StrapFeatureBits.fromBlob(
      Uint8List.fromList([
        0x01, 0x0A, //
        0x01, 0x01, //
        0x04, 0x08, 0x00, 0x10, 0x00,
      ]),
    );

    expect(bits, isNotNull);
    expect(bits!.hasGroup(2), isTrue);
    expect(bits.hasGroup(4), isTrue);
    expect(bits.activityRecordSize, 8);
  });

  test('an activity record size of 4 or less reads as 4', () {
    final bits = StrapFeatureBits.fromBlob(
      Uint8List.fromList([0x01, 0x08, 0x02, 0x02, 0x00]),
    );

    expect(bits, isNotNull);
    expect(bits!.activityRecordSize, 4);
  });

  test('a blob shorter than the header is rejected', () {
    expect(StrapFeatureBits.fromBlob(Uint8List.fromList([0x01])), isNull);
  });

  test('a block that runs past the end is rejected', () {
    final bits = StrapFeatureBits.fromBlob(
      Uint8List.fromList([0x01, 0x02, 0x05, 0x00]),
    );

    expect(bits, isNull);
  });

  test('five one byte blocks keep their own bits', () {
    final bits = StrapFeatureBits.fromBlob(
      Uint8List.fromList([
        0x01, 0x1F, //
        0x01, 0x01, //
        0x01, 0x03, //
        0x01, 0x05, //
        0x01, 0x09, //
        0x01, 0x11,
      ]),
    );

    expect(bits, isNotNull);
    for (var group = 1; group <= 5; group++) {
      expect(bits!.hasGroup(group), isTrue);
      expect(bits.bit(group, 0), isTrue);
    }
    // Block 2 carries bit 1 and block 5 carries bit 4; the others carry bit 0
    // alone.
    expect(bits!.bit(1, 1), isFalse);
    expect(bits.bit(2, 1), isTrue);
    expect(bits.bit(3, 1), isFalse);
    expect(bits.bit(4, 1), isFalse);
    expect(bits.bit(5, 1), isFalse);
    expect(bits.bit(5, 4), isTrue);
    expect(bits.bit(5, 8), isFalse);
    expect(bits.activityRecordSize, isNull);
  });
}
