import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/goals.dart';

void main() {
  group('Goals', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('test/contract_fixtures/live/goals.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses every goal, its range and the 30-day suggestion', () {
      final goals = Goals.fromJson(json);

      expect(goals.steps, 11000);
      expect(goals.sleepMin, 465);
      expect(goals.activeHours, 10);
      expect(goals.workoutsPerWeek, 4);
      expect(goals.activeKcal, 400);
      expect(goals.value(GoalKind.sleepMin), 465);
      expect(goals.limit(GoalKind.steps).min, 1000);
      expect(goals.limit(GoalKind.steps).max, 50000);
      expect(goals.limit(GoalKind.steps).step, 500);
      expect(goals.suggestion(GoalKind.workoutsPerWeek), 4);
      expect(goals.suggestion(GoalKind.activeKcal), isNull);
      expect(goals.isSet, isTrue);
    });

    test('the range rejects a value outside it', () {
      final limit = Goals.fromJson(json).limit(GoalKind.steps);

      expect(limit.allows(60000), isFalse);
      expect(limit.allows(1000), isTrue);
      expect(limit.allows(50000), isTrue);
    });

    test('the range rejects a value off its step', () {
      final limit = Goals.fromJson(json).limit(GoalKind.steps);

      expect(limit.allows(10250), isFalse);
      expect(limit.allows(10500), isTrue);
      expect(limit.allows(999), isFalse);
      expect(limit.allows(50500), isFalse);
      const sleep = GoalLimit(min: 300, max: 720, step: 15);
      expect(sleep.allows(315), isTrue);
      expect(sleep.allows(320), isFalse);
      expect(sleep.allows(720), isTrue);
    });

    test('goals without saved values are not set', () {
      final goals = Goals.fromJson({
        'limits': json['limits'],
        'suggested': {'steps': 10000, 'sleepMin': 465, 'workoutsPerWeek': 3},
      });

      expect(goals.steps, isNull);
      expect(goals.isSet, isFalse);
      expect(goals.targets, isNull);
      expect(goals.suggestion(GoalKind.steps), 10000);
      expect(goals.suggestion(GoalKind.activeHours), isNull);
    });

    test('the targets hold every saved value', () {
      final targets = Goals.fromJson(json).targets;

      expect(targets, isNotNull);
      expect(targets!.steps, 11000);
      expect(targets.value(GoalKind.workoutsPerWeek), 4);
      expect(GoalTargets.fromJson(targets.toJson()).toJson(), targets.toJson());
    });

    test('round trips the fixture without losing a key', () {
      final goals = Goals.fromJson(json);

      expect(Goals.fromJson(goals.toJson()).toJson(), goals.toJson());
    });
  });
}
