import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';

Map<String, dynamic> _row() => {
  'kind': 'workout',
  'dayKey': '2026-08-01',
  'startedAt': '2026-08-01T06:00:00Z',
  'endedAt': '2026-08-01T06:45:00Z',
  'durationSec': 2700,
  'sportType': 1,
  'sportName': 'Outdoor Run',
  'hasDetail': false,
};

void main() {
  group('ActivityMetric new fields', () {
    test('a row without distanceM, sets and sportId parses as null', () {
      final activity = ActivityMetric.fromJson(_row());

      expect(activity.distanceM, isNull);
      expect(activity.sets, isNull);
      expect(activity.sportId, isNull);
    });

    test('toJson leaves the new fields out when null', () {
      final json = ActivityMetric.fromJson(_row()).toJson();

      expect(json.containsKey('distanceM'), isFalse);
      expect(json.containsKey('sets'), isFalse);
      expect(json.containsKey('sportId'), isFalse);
    });

    test('toJson keeps the new fields when the server sends them', () {
      final activity = ActivityMetric.fromJson({
        ..._row(),
        'distanceM': 5120,
        'sets': 4,
        'sportId': 'run',
      });

      expect(activity.distanceM, 5120);
      expect(activity.sets, 4);
      expect(activity.sport?.name, 'Run');
      final json = activity.toJson();
      expect(json['distanceM'], 5120);
      expect(json['sets'], 4);
      expect(json['sportId'], 'run');
    });

    test('sport falls back to the strap type without a sportId', () {
      final activity = ActivityMetric.fromJson({..._row(), 'sportType': 52});

      expect(activity.sport?.id, 'strength');
    });
  });
}
