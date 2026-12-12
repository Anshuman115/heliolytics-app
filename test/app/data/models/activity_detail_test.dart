import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/activity_detail.dart';

void main() {
  group('ActivityDetail', () {
    test('round trips every summary field', () {
      final detail = ActivityDetail.fromJson(_json);

      expect(detail.steps, 6120);
      expect(detail.loadUsual, 74);
      expect(detail.hrDropBpm, 24);
      expect(detail.compareToLast?.paceDeltaSec, -8);
      expect(detail.vo2Max, 46);
      expect(detail.elevationGainM, 42);
      expect(detail.workSec, 40);
      expect(detail.restSec, 20);
      expect(detail.breathRpm, 11);
      expect(detail.mindfulWeek?.done, 3);
      expect(detail.mindfulWeek?.total, 4);
      expect(detail.avgRestDropBpm, 14);
      expect(detail.avgRestSec, 72);
      expect(detail.sets!.single.done, isFalse);

      final json = detail.toJson();
      expect(json['steps'], 6120);
      expect(json['loadUsual'], 74);
      expect(json['hrDropBpm'], 24);
      expect(json['vo2Max'], 46);
      expect(json['elevationGainM'], 42);
      expect(json['workSec'], 40);
      expect(json['breathRpm'], 11);
      expect(json['avgRestSec'], 72);
      expect(json['avgRestDropBpm'], 14);
      expect(
        (json['compareToLast'] as Map<String, dynamic>)['paceDeltaSec'],
        -8,
      );
      final reread = ActivityDetail.fromJson(json);
      expect(reread.compareToLast?.distanceM, 5000);
      expect(reread.mindfulWeek?.total, 4);
      expect(reread.sets!.single.exercise, 'Squat');
    });

    test('absent optional fields stay out of the json', () {
      final detail = ActivityDetail.fromJson(_json);

      final json = detail.toJson();
      expect(json.containsKey('steps'), isTrue);
      expect(json.containsKey('workSec'), isTrue);
      // A detail with no optional summary values omits them entirely.
      final bare = ActivityDetail.fromJson({
        ..._json,
        'steps': null,
        'loadUsual': null,
        'hrDropBpm': null,
        'compareToLast': null,
        'vo2Max': null,
        'elevationGainM': null,
        'workSec': null,
        'restSec': null,
        'breathRpm': null,
        'mindfulWeek': null,
        'avgRestSec': null,
        'avgRestDropBpm': null,
      });
      expect(bare.steps, isNull);
      expect(bare.compareToLast, isNull);
      expect(bare.vo2Max, isNull);
      final bareJson = bare.toJson();
      expect(bareJson.containsKey('steps'), isFalse);
      expect(bareJson.containsKey('loadUsual'), isFalse);
      expect(bareJson.containsKey('hrDropBpm'), isFalse);
      expect(bareJson.containsKey('compareToLast'), isFalse);
      expect(bareJson.containsKey('vo2Max'), isFalse);
      expect(bareJson.containsKey('elevationGainM'), isFalse);
      expect(bareJson.containsKey('workSec'), isFalse);
      expect(bareJson.containsKey('restSec'), isFalse);
      expect(bareJson.containsKey('breathRpm'), isFalse);
      expect(bareJson.containsKey('mindfulWeek'), isFalse);
      expect(bareJson.containsKey('avgRestSec'), isFalse);
      expect(bareJson.containsKey('avgRestDropBpm'), isFalse);
    });

    test('a set without an exercise omits the key', () {
      final detail = ActivityDetail.fromJson({
        ..._json,
        'sets': [
          {'n': 1, 'reps': 8, 'kg': 60, 'at': '2026-12-06T01:50:00Z'},
        ],
      });

      expect(detail.sets!.single.exercise, isNull);
      final setJson = detail.toJson()['sets'] as List<dynamic>;
      expect(
        (setJson.single as Map<String, dynamic>).containsKey('exercise'),
        isFalse,
      );
      expect((setJson.single as Map<String, dynamic>).containsKey('n'), isTrue);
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
  'durationSec': 2538,
  'distanceM': 6000,
  'avgHr': 148,
  'maxHr': 176,
  'minHr': 98,
  'calories': 412,
  'trainingLoad': 86,
  'trainingEffect': 3.4,
  'recoveryHours': 22,
  'steps': 6120,
  'loadUsual': 74,
  'hrDropBpm': 24,
  'compareToLast': {'id': 'act_00Z', 'distanceM': 5000, 'paceDeltaSec': -8},
  'vo2Max': 46,
  'elevationGainM': 42,
  'workSec': 40,
  'restSec': 20,
  'breathRpm': 11,
  'mindfulWeek': {'done': 3, 'total': 4},
  'avgRestSec': 72,
  'avgRestDropBpm': 14,
  'hasDetail': true,
  'zones': [
    {'zone': 0, 'sec': 60},
  ],
  'splits': [
    {'km': 1, 'sec': 440},
  ],
  'sets': [
    {
      'n': 1,
      'reps': 8,
      'kg': 60,
      'exercise': 'Squat',
      'done': false,
      'at': '2026-12-06T01:50:00Z',
    },
  ],
  'rounds': [
    {'round': 1, 'bpm': 158},
  ],
  'source': 'recorded',
};
