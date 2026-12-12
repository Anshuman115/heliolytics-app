import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/your_normal.dart';

void main() {
  test('a reading on either edge is inside the usual band', () {
    const signal = YourNormalSignal(id: 'hrv', today: 52, low: 44, high: 68);

    expect(normalZone(44, signal), NormalZone.normal);
    expect(normalZone(68, signal), NormalZone.normal);
    expect(normalZone(52, signal), NormalZone.normal);
    expect(normalZone(43.9, signal), NormalZone.low);
    expect(normalZone(68.1, signal), NormalZone.high);
  });

  test('a signal without a band has no zone', () {
    const signal = YourNormalSignal(id: 'hrv', today: 52);

    expect(normalZone(52, signal), isNull);
  });

  group('zoneOf', () {
    test('a value inside the band or on either edge is normal', () {
      expect(zoneOf(44, 44, 60), NormalZone.normal);
      expect(zoneOf(52, 44, 60), NormalZone.normal);
      expect(zoneOf(60, 44, 60), NormalZone.normal);
    });

    test('a value below the band is low and above it is high', () {
      expect(zoneOf(43.9, 44, 60), NormalZone.low);
      expect(zoneOf(60.1, 44, 60), NormalZone.high);
    });

    test('a missing value or edge has no zone', () {
      expect(zoneOf(null, 44, 60), isNull);
      expect(zoneOf(52, null, 60), isNull);
      expect(zoneOf(52, 44, null), isNull);
      expect(
        normalZone(52, const YourNormalSignal(id: 'hrv', low: 44, high: 60)),
        NormalZone.normal,
      );
      expect(normalZone(52, null), isNull);
    });
  });
}
