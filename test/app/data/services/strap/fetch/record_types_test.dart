import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

void main() {
  test('fetch order matches the ticket 123 production order', () {
    expect(strapRecordTypes.map((type) => type.code).toList(), [
      0x3A,
      0x42,
      0x48,
      0x01,
      0x05,
      0x06,
      0x49,
      0x13,
      0x12,
      0x25,
      0x26,
      0x27,
      0x3B,
      0x0D,
      0x38,
      0x39,
      0x46,
      0x3D,
      0x4A,
      0x4C,
      0x57,
      0x58,
      0x4E,
      0x2C,
      0x2E,
      0x02,
      0x55,
      0x08,
      0x0B,
      0x11,
      0x1E,
      0x30,
      0x3F,
      0x40,
      0x07,
    ]);
  });

  test('production types keep the same relative order', () {
    final full = strapRecordTypes.map((type) => type.code).toList();
    expect(productionRecordTypes.map((type) => type.code).toList(), [
      0x3A,
      0x42,
      0x48,
      0x01,
      0x05,
      0x06,
      0x49,
      0x13,
      0x12,
      0x25,
      0x26,
      0x27,
      0x3B,
      0x0D,
      0x38,
      0x39,
      0x46,
      0x3D,
      0x4A,
      0x4C,
      0x57,
      0x4E,
      0x2C,
      0x2E,
      0x02,
      0x55,
      0x08,
      0x0B,
      0x11,
      0x1E,
      0x30,
      0x3F,
      0x40,
      0x07,
    ]);
    final produced = productionRecordTypes.map((type) => type.code).toList();
    for (var i = 1; i < produced.length; i++) {
      expect(
        full.indexOf(produced[i]),
        greaterThan(full.indexOf(produced[i - 1])),
      );
    }
  });
}
