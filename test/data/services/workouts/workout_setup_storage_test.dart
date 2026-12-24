import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';

import '../../../support/memory_settings.dart';

const _run = WorkoutSetup(outdoor: true);
const _yoga = WorkoutSetup(outdoor: false);

void main() {
  test('each sport keeps its own last setup', () async {
    final storage = WorkoutSetupStorage(await openMemorySettings());

    await storage.save('run', _run);
    await storage.save('yoga', _yoga);

    final run = await storage.read('run');
    final yoga = await storage.read('yoga');

    expect(run?.outdoor, isTrue);
    expect(yoga, isNotNull);
    expect(yoga?.outdoor, isFalse);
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
