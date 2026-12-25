import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/sport.dart';

void main() {
  group('ActivityDetail', () {
    test('round trips every summary field', () {
      final detail = ActivityDetail.fromJson(_json);

      expect(detail.steps, 6120);
      expect(detail.loadUsual, 8.9);
      expect(detail.trainingLoad, 9.6);
      expect(detail.hrDropBpm, 24);
      expect(detail.compareToLast?.paceDeltaSec, -8);
      expect(detail.compareToLast?.dayKey, '2026-11-27');
      expect(detail.compareToLast?.avgHrDelta, -4);
      expect(detail.caloriesEstimated, isFalse);
      expect(detail.splits!.single.zone, 3);
      expect(detail.originalStart, DateTime.utc(2026, 12, 6, 1, 35));
      expect(detail.originalEnd, DateTime.utc(2026, 12, 6, 2, 25));

      final json = detail.toJson();
      expect(json['steps'], 6120);
      expect(json['loadUsual'], 8.9);
      expect(json['trainingLoad'], 9.6);
      expect(json['caloriesEstimated'], isFalse);
      expect(json['hrDropBpm'], 24);
      expect(json['originalStart'], '2026-12-06T01:35:00.000Z');
      expect(json['originalEnd'], '2026-12-06T02:25:00.000Z');
      expect(
        (json['compareToLast'] as Map<String, dynamic>)['paceDeltaSec'],
        -8,
      );
      final reread = ActivityDetail.fromJson(json);
      expect(reread.compareToLast?.distanceM, 5000);
      expect(reread.splits!.single.zone, 3);
    });

    test('absent optional fields stay out of the json', () {
      final detail = ActivityDetail.fromJson(_json);

      final json = detail.toJson();
      expect(json.containsKey('steps'), isTrue);
      // A detail with no optional summary values omits them entirely.
      final bare = ActivityDetail.fromJson({
        ..._json,
        'steps': null,
        'loadUsual': null,
        'hrDropBpm': null,
        'compareToLast': null,
        'caloriesEstimated': null,
        'trainingLoad': null,
      });
      expect(bare.steps, isNull);
      expect(bare.compareToLast, isNull);
      final bareJson = bare.toJson();
      expect(bareJson.containsKey('steps'), isFalse);
      expect(bareJson.containsKey('loadUsual'), isFalse);
      expect(bareJson.containsKey('hrDropBpm'), isFalse);
      expect(bareJson.containsKey('compareToLast'), isFalse);
      expect(bareJson.containsKey('caloriesEstimated'), isFalse);
      expect(bareJson.containsKey('trainingLoad'), isFalse);
    });

    test('a phone sportId titles the detail and picks its family', () {
      final detail = ActivityDetail.fromJson({
        ..._json,
        'sportType': 0,
        'sportName': '',
        'sportId': 'elliptical',
        'distanceM': 0,
      });

      expect(detail.title, 'Elliptical');
      expect(detail.family, SportFamily.indoorCardio);
      expect(detail.sport?.name, 'Elliptical');
      expect(detail.toJson()['sportId'], 'elliptical');
    });

    test('a detail without a sportId omits it from the json', () {
      final detail = ActivityDetail.fromJson(_json);

      expect(detail.title, 'Outdoor Running');
      expect(detail.sportId, isNull);
      expect(detail.toJson().containsKey('sportId'), isFalse);
    });

    test('sport 223 names Activity and an unknown id names Activity <id>', () {
      final strap = ActivityDetail.fromJson({
        ..._json,
        'sportName': '',
        'sportType': 223,
      });
      final unknown = ActivityDetail.fromJson({
        ..._json,
        'sportName': '',
        'sportType': 9999,
      });

      expect(strap.title, 'Activity');
      expect(unknown.title, 'Activity 9999');
    });
  });
}

const Map<String, dynamic> _json = {
  'id': 'act_01J',
  'kind': 'workout',
  'sportType': 1,
  'sportName': 'Outdoor Running',
  'dayKey': '2026-12-06',
  'startedAt': '2026-12-06T01:40:00Z',
  'endedAt': '2026-12-06T02:22:18Z',
  'originalStart': '2026-12-06T01:35:00Z',
  'originalEnd': '2026-12-06T02:25:00Z',
  'durationSec': 2538,
  'distanceM': 6000,
  'avgHr': 148,
  'maxHr': 176,
  'minHr': 98,
  'calories': 412,
  'trainingLoad': 9.6,
  'trainingEffect': 3.4,
  'recoveryHours': 22,
  'steps': 6120,
  'loadUsual': 8.9,
  'caloriesEstimated': false,
  'hrDropBpm': 24,
  'compareToLast': {
    'id': 'act_00Z',
    'distanceM': 5000,
    'paceDeltaSec': -8,
    'dayKey': '2026-11-27',
    'avgHrDelta': -4,
  },
  'hasDetail': true,
  'zones': [
    {'zone': 0, 'sec': 60},
  ],
  'splits': [
    {'km': 1, 'sec': 440, 'zone': 3},
  ],
  'source': 'recorded',
};
