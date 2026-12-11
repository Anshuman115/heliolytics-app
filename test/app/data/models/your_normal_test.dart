import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/your_normal.dart';

void main() {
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
