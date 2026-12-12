import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/night_vitals.dart';

void main() {
  test('NightVitals round trips the served night', () {
    final json = <String, dynamic>{
      'dayKey': '2026-12-06',
      'sleepStart': '2026-12-05T23:04:00.000Z',
      'sleepEnd': '2026-12-06T06:41:00.000Z',
      'hrMin': 47,
      'hrMinAt': '2026-12-06T03:12:00.000Z',
      'hrAvgAsleep': 54,
      'hrv': 52,
      'hrSeries': [
        {'ts': '2026-12-05T23:05:00.000Z', 'value': 58},
        {'ts': '2026-12-05T23:10:00.000Z', 'value': 56},
      ],
      'breathSeries': [
        {'ts': '2026-12-05T23:05:00.000Z', 'value': 14.2},
        {'ts': '2026-12-05T23:10:00.000Z', 'value': 14.0},
      ],
    };

    final vitals = NightVitals.fromJson(json);

    expect(vitals.toJson(), json);
    expect(vitals.sleepStart, DateTime.utc(2026, 12, 5, 23, 4));
    expect(vitals.hrMinAt, DateTime.utc(2026, 12, 6, 3, 12));
    expect(vitals.hrMinAt!.isUtc, isTrue);
    expect(vitals.hrv, 52);
    expect(vitals.hrSeries, hasLength(2));
    expect(vitals.hrSeries.first.value, 58);
    expect(vitals.breathSeries.last.value, 14);
  });

  test('a night with no heart rate has empty lines and no vitals', () {
    final vitals = NightVitals.fromJson({'dayKey': '2026-12-06'});

    expect(vitals.toJson(), {
      'dayKey': '2026-12-06',
      'hrSeries': [],
      'breathSeries': [],
    });
    expect(vitals.hrMin, isNull);
    expect(vitals.hrv, isNull);
    expect(vitals.sleepStart, isNull);
  });
}
