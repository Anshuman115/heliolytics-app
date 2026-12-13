import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

void main() {
  test('every uploaded part name matches the server part key pattern', () {
    final serverPattern = RegExp(
      r'^(0x[0-9A-F]{2}|ch[0-9a-f]{4}_[0-9a-f]{2}|probe)$',
    );
    for (final key in [
      for (final type in productionRecordTypes) type.key,
      ...channelJobParts,
    ]) {
      expect(serverPattern.hasMatch(key), isTrue, reason: key);
    }
  });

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
    ]);
    final produced = productionRecordTypes.map((type) => type.code).toList();
    for (var i = 1; i < produced.length; i++) {
      expect(
        full.indexOf(produced[i]),
        greaterThan(full.indexOf(produced[i - 1])),
      );
    }
  });

  test('0x58 is a raw-only per-minute type and 0x07 is dump only', () {
    final minute = strapRecordType(0x58)!;
    expect(minute.use, RecordUse.rawOnly);
    expect(minute.layout, RecordLayout.roundRelative);
    expect(minute.stride, 12);
    expect(productionFetchTypeCodes, contains('0x58'));
    expect(productionFetchTypeCodes, isNot(contains('0x07')));
    expect(strapRecordType(0x07)!.use, RecordUse.dumpOnly);
  });

  test('the dump list still holds 0x58 and 0x07, with 0x07 last', () {
    final codes = strapRecordTypes.map((type) => type.code).toList();
    expect(codes, containsAll([0x58, 0x07]));
    expect(codes.last, 0x07);
  });

  test('every label says what the type is (ticket 130)', () {
    const labels = {
      0x27: 'Oxygen-desaturation event',
      0x46: 'Recovery HR after a workout',
      0x4A: 'Sleep oxygen-desaturation summary',
      0x4E: 'HRV SDNN',
      0x57: 'Per-second HR v2',
      0x55: 'Per-second HR (older)',
      0x58: 'Per-minute activity',
      0x39: 'Sleep respiratory events',
      0x3B: 'Workout training effect and recovery',
      0x26: 'Sleep SpO2',
      0x2C: 'Device statistics',
      0x3A: 'Daily resting HR',
      0x3D: 'Daily max exercise HR',
      0x42: 'Sleep plan',
      0x4C: 'Per-second HR (oldest form)',
      0x02: 'Manual HR',
      0x07: 'Firmware log',
      0x08: 'PPG/RR (AF RR)',
      0x0B: 'AF PPG',
      0x11: 'AF result',
      0x1E: 'AF ACC',
      0x30: 'Body temperature',
      0x3F: 'Type 0x3F',
      0x40: 'Type 0x40',
    };
    final actual = {for (final type in strapRecordTypes) type.code: type.label};

    for (final entry in labels.entries) {
      expect(
        actual[entry.key],
        entry.value,
        reason: '0x${entry.key.toRadixString(16)}',
      );
    }
    for (final type in strapRecordTypes) {
      expect(type.label, isNot(contains('not fetched')));
      expect(type.label, isNot(contains('rejected')));
      expect(type.label, isNot(contains('raw only')));
    }
  });
}
