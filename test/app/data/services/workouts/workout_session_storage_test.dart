import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:heliolytics/app/data/services/workouts/workout_session_storage.dart';

void main() {
  late Directory directory;
  late Box<String> box;
  late WorkoutSessionStorage storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('heliolytics-workout-');
    Hive.init(directory.path);
    box = await Hive.openBox<String>('workout_session_test_box');
    storage = WorkoutSessionStorage(box: box);
  });

  tearDown(() async {
    await box.close();
    await directory.delete(recursive: true);
  });

  Map<String, dynamic> reading(int n) => {'ts': 't$n', 'hr': 100 + n};

  test('meta and readings read back after the box is reopened', () async {
    await storage.setActive('w_1');
    await storage.saveMeta('w_1', {'sportId': 'run'});
    await storage.saveSamples('w_1', 0, [reading(0), reading(1)]);
    await box.close();

    box = await Hive.openBox<String>('workout_session_test_box');
    storage = WorkoutSessionStorage(box: box);

    expect(storage.readActive(), 'w_1');
    expect(storage.readMeta('w_1'), {'sportId': 'run'});
    expect(storage.readSamples('w_1'), [reading(0), reading(1)]);
    expect(storage.clientIds(), ['w_1']);
  });

  test('readings are read across chunks in order', () async {
    await storage.saveSamples('w_1', 0, [reading(0), reading(1)]);
    await storage.saveSamples('w_1', 1, [reading(2)]);
    await storage.saveSamples('w_1', 2, [reading(3)]);

    expect(storage.readSamples('w_1'), [
      reading(0),
      reading(1),
      reading(2),
      reading(3),
    ]);
  });

  test('rewriting the newest chunk replaces it', () async {
    await storage.saveSamples('w_1', 0, [reading(0)]);
    await storage.saveSamples('w_1', 0, [reading(0), reading(1)]);

    expect(storage.readSamples('w_1'), [reading(0), reading(1)]);
  });

  test(
    'delete removes one workout, its readings and its active mark',
    () async {
      await storage.setActive('w_1');
      await storage.saveMeta('w_1', {'a': 1});
      await storage.saveSamples('w_1', 0, [reading(0)]);
      await storage.saveMeta('w_10', {'a': 2});
      await storage.saveSamples('w_10', 0, [reading(9)]);

      await storage.delete('w_1');

      expect(storage.readMeta('w_1'), isNull);
      expect(storage.readSamples('w_1'), isEmpty);
      expect(storage.readActive(), isNull);
      expect(storage.readMeta('w_10'), {'a': 2});
      expect(storage.readSamples('w_10'), [reading(9)]);
    },
  );

  test('an undecodable entry reads as missing', () async {
    await box.put('meta:w_1', 'not json');
    await box.put('samples:w_2:0', 'not json');

    expect(storage.readMeta('w_1'), isNull);
    expect(storage.readSamples('w_2'), isEmpty);
  });

  test('without a box nothing is kept and nothing throws', () async {
    final none = WorkoutSessionStorage();

    await none.saveMeta('w_1', {'a': 1});
    await none.setActive('w_1');

    expect(none.readActive(), isNull);
    expect(none.clientIds(), isEmpty);
  });
}
