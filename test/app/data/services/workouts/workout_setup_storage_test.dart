import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

import '../../../../support/memory_settings.dart';

const _run = WorkoutSetup(
  goal: DistanceGoal.distance,
  distanceM: 5000,
  zoneLow: 2,
  zoneHigh: 3,
  intervalReps: 6,
  intervalRepDistanceM: 400,
  intervalRestSec: 90,
  outdoor: true,
  askToEnd: true,
);

const _yoga = WorkoutSetup(
  mindMode: MindBodyMode.time,
  mindTimeSec: 1200,
  quietStrap: true,
);

void main() {
  test('each sport keeps its own last setup', () async {
    final storage = WorkoutSetupStorage(await openMemorySettings());

    await storage.save('run', _run);
    await storage.save('yoga', _yoga);

    final run = await storage.read('run');
    final yoga = await storage.read('yoga');

    expect(run?.goal, DistanceGoal.distance);
    expect(run?.distanceM, 5000);
    expect(run?.zoneLow, 2);
    expect(run?.zoneHigh, 3);
    expect(run?.intervalReps, 6);
    expect(run?.intervalRepDistanceM, 400);
    expect(run?.intervalRestSec, 90);
    expect(run?.outdoor, isTrue);
    expect(run?.askToEnd, isTrue);
    expect(yoga?.mindMode, MindBodyMode.time);
    expect(yoga?.mindTimeSec, 1200);
    expect(yoga?.quietStrap, isTrue);
    expect(yoga?.distanceM, isNull);
  });

  test('a sport with no saved setup reads as null', () async {
    final storage = WorkoutSetupStorage(await openMemorySettings());

    expect(await storage.read('run'), isNull);
  });

  test('an unreadable copy reads as null', () async {
    final storage = WorkoutSetupStorage(
      await openMemorySettings({WorkoutSetupStorage.keyFor('run'): 'not json'}),
    );

    expect(await storage.read('run'), isNull);
  });
}
