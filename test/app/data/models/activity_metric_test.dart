import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/sport.dart';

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

    test('trainingLoad, loadVsUsual and auto parse as null when absent', () {
      final activity = ActivityMetric.fromJson(_row());

      expect(activity.trainingLoad, isNull);
      expect(activity.loadVsUsual, isNull);
      expect(activity.auto, isNull);
      expect(activity.isAuto, isFalse);
      final json = activity.toJson();
      expect(json.containsKey('trainingLoad'), isFalse);
      expect(json.containsKey('loadVsUsual'), isFalse);
      expect(json.containsKey('auto'), isFalse);
    });

    test('trainingLoad, loadVsUsual and auto parse and round trip', () {
      final activity = ActivityMetric.fromJson({
        ..._row(),
        'trainingLoad': 86,
        'loadVsUsual': 1.16,
        'auto': true,
      });

      expect(activity.trainingLoad, 86);
      expect(activity.loadVsUsual, 1.16);
      expect(activity.auto, isTrue);
      expect(activity.isAuto, isTrue);
      final json = activity.toJson();
      expect(json['trainingLoad'], 86);
      expect(json['loadVsUsual'], 1.16);
      expect(json['auto'], isTrue);
    });

    test('isAuto falls back to kind when the auto flag is absent', () {
      final auto = ActivityMetric.fromJson({..._row(), 'kind': 'auto'});

      expect(auto.auto, isNull);
      expect(auto.isAuto, isTrue);
    });

    test('sport 223 names Activity and an unknown id names Activity <id>', () {
      final strap = ActivityMetric.fromJson({
        ..._row(),
        'sportName': '',
        'sportType': 223,
      });
      final unknown = ActivityMetric.fromJson({
        ..._row(),
        'sportName': '',
        'sportType': 9999,
      });

      expect(strap.title, 'Activity');
      expect(unknown.title, 'Activity 9999');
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

    test('a phone sportId titles the row when sportName is empty', () {
      final activity = ActivityMetric.fromJson({
        ..._row(),
        'sportType': 0,
        'sportName': '',
        'sportId': 'elliptical',
        'distanceM': 0,
      });

      expect(activity.title, 'Elliptical');
      expect(activity.sport?.family, SportFamily.indoorCardio);
    });

    test('sport falls back to the strap type without a sportId', () {
      final activity = ActivityMetric.fromJson({..._row(), 'sportType': 52});

      expect(activity.sport?.id, 'strength');
    });
  });
}
