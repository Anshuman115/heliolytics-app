import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';

WorkoutSetup _everyField() => const WorkoutSetup(
  goal: DistanceGoal.intervals,
  distanceM: 5000,
  timeSec: 1800,
  zoneLow: 2,
  zoneHigh: 3,
  intervalReps: 6,
  intervalRepDistanceM: 400,
  intervalRepSec: 75,
  intervalRestSec: 90,
  strengthMode: StrengthMode.plan,
  strengthSets: 4,
  strengthRestSec: 90,
  trackSets: true,
  logReps: true,
  endRestEarly: true,
  hiitMode: HiitMode.everyMinute,
  hiitRounds: 10,
  hiitWorkSec: 60,
  hiitRestSec: 0,
  hiitPreset: HiitPreset.custom,
  warmUp: true,
  gameMode: GameMode.periods,
  gameSplit: PeriodSplit.quarters,
  periodMin: 12,
  breakMin: 2,
  mindMode: MindBodyMode.time,
  mindTimeSec: 1200,
  quietStrap: true,
  outdoor: true,
  askToEnd: true,
);

Sport _sport(String id, SportFamily family, {bool gps = false}) =>
    Sport(id: id, name: id, family: family, gps: gps);

void main() {
  test('WorkoutSetup round trips every field', () {
    final setup = _everyField();

    expect(WorkoutSetup.fromJson(setup.toJson()).toJson(), setup.toJson());
  });

  test('WorkoutSetup starts a distance sport on the OpenPencil frame', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('run', SportFamily.distance, gps: true),
    );

    expect(setup.goal, DistanceGoal.distance);
    expect(setup.distanceM, 5000);
    expect(setup.zoneLow, 2);
    expect(setup.zoneHigh, 3);
    expect(setup.intervalReps, 6);
    expect(setup.intervalRepDistanceM, 400);
    expect(setup.intervalRepSec, isNull);
    expect(setup.intervalRestSec, 90);
    expect(setup.outdoor, isTrue);
    expect(setup.askToEnd, isTrue);
  });

  test('WorkoutSetup starts an indoor cardio sport on a time goal', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('rowing_machine', SportFamily.indoorCardio),
    );

    expect(setup.goal, DistanceGoal.time);
    expect(setup.timeSec, 1800);
    expect(setup.outdoor, isFalse);
    expect(setup.askToEnd, isTrue);
  });

  test('WorkoutSetup starts a strength sport on the plan frame', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('strength', SportFamily.strengthIntervals),
    );

    expect(setup.strengthMode, StrengthMode.plan);
    expect(setup.strengthSets, 4);
    expect(setup.strengthRestSec, 90);
    expect(setup.trackSets, isTrue);
    expect(setup.logReps, isTrue);
    expect(setup.endRestEarly, isFalse);
  });

  test('WorkoutSetup starts HIIT on the tabata frame', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('hiit', SportFamily.strengthIntervals),
    );

    expect(setup.hiitMode, HiitMode.timed);
    expect(setup.hiitPreset, HiitPreset.tabata);
    expect(setup.hiitRounds, 8);
    expect(setup.hiitWorkSec, 20);
    expect(setup.hiitRestSec, 10);
    expect(setup.warmUp, isTrue);
    expect(setup.strengthSets, isNull);
  });

  test('WorkoutSetup starts a mind and body sport on the yoga frame', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('yoga', SportFamily.mindBody),
    );

    expect(setup.mindMode, MindBodyMode.time);
    expect(setup.mindTimeSec, 1200);
    expect(setup.quietStrap, isTrue);
    expect(setup.askToEnd, isFalse);
  });

  test('WorkoutSetup starts a game sport on the halves frame', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('football', SportFamily.games),
    );

    expect(setup.gameMode, GameMode.periods);
    expect(setup.gameSplit, PeriodSplit.halves);
    expect(setup.periodMin, 45);
    expect(setup.breakMin, 15);
  });

  test('WorkoutSetup starts an other sport on a time goal', () {
    final setup = WorkoutSetup.defaultsFor(
      _sport('martial_arts', SportFamily.other),
    );

    expect(setup.goal, DistanceGoal.time);
    expect(setup.timeSec, 1800);
    expect(setup.outdoor, isFalse);
    expect(setup.askToEnd, isFalse);
  });
}
