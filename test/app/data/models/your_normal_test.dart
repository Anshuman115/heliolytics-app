import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/your_normal.dart';

void main() {
  test('a reading on either edge is inside the usual band', () {
    const signal = YourNormalSignal(id: 'hrv', today: 52, low: 44, high: 68);

    expect(normalZone(44, signal), NormalZone.inside);
    expect(normalZone(68, signal), NormalZone.inside);
    expect(normalZone(52, signal), NormalZone.inside);
    expect(normalZone(43.9, signal), NormalZone.below);
    expect(normalZone(68.1, signal), NormalZone.above);
  });

  test('a signal without a band has no zone', () {
    const signal = YourNormalSignal(id: 'hrv', today: 52);

    expect(normalZone(52, signal), isNull);
  });
}
