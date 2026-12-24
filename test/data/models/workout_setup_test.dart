import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_setup.dart';

Sport _sport(String id, SportFamily family, {bool gps = false}) =>
    Sport(id: id, name: id, family: family, gps: gps);

void main() {
  test('WorkoutSetup starts a GPS sport outdoors', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('run', SportFamily.distance, gps: true),
    );

    expect(setup.outdoor, isTrue);
  });

  test('WorkoutSetup starts a non-GPS sport indoors', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('badminton', SportFamily.games),
    );

    expect(setup.outdoor, isFalse);
  });

  test('WorkoutSetup round trips outdoor false', () {
    const setup = WorkoutSetup(outdoor: false);

    final copy = WorkoutSetup.fromJson(setup.toJson());

    expect(copy.outdoor, isFalse);
    expect(copy.toJson(), setup.toJson());
  });

  test('a full setup written by the old app still parses', () {
    final oldJson = <String, dynamic>{
      'goal': 'intervals',
      'distanceM': 5000,
      'timeSec': 1800,
      'zoneLow': 2,
      'zoneHigh': 3,
      'intervalReps': 6,
      'intervalRepDistanceM': 400,
      'intervalRepSec': 75,
      'intervalRestSec': 90,
      'strengthMode': 'plan',
      'strengthSets': 4,
      'strengthRestSec': 90,
      'trackSets': true,
      'logReps': true,
      'endRestEarly': true,
      'hiitMode': 'everyMinute',
      'hiitRounds': 10,
      'hiitWorkSec': 60,
      'hiitRestSec': 0,
      'hiitPreset': 'custom',
      'warmUp': true,
      'gameMode': 'periods',
      'gameSplit': 'quarters',
      'periodMin': 12,
      'breakMin': 2,
      'mindMode': 'time',
      'mindTimeSec': 1200,
      'quietStrap': true,
      'outdoor': true,
      'askToEnd': true,
    };

    final setup = WorkoutSetup.fromJson(oldJson);

    expect(setup.outdoor, isTrue);
    expect(setup.toJson(), {'outdoor': true});
  });
}
