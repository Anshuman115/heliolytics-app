import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/rewards.dart';

void main() {
  group('Rewards', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/rewards.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses this week against its goal', () {
      final rewards = Rewards.fromJson(json);

      expect(rewards.week.count, 3);
      expect(rewards.week.goal, 4);
      expect(rewards.week.days, ['2026-11-30', '2026-12-02', '2026-12-04']);
    });

    test('parses the streak with its best and the weeks that met the goal', () {
      final rewards = Rewards.fromJson(json);

      expect(rewards.streak.current, 6);
      expect(rewards.streak.best, 9);
      expect(rewards.streak.weeks.last, '2026-11-23');
      expect(rewards.streak.weeks, hasLength(9));
    });

    test('reads each best by kind and counts the ones set', () {
      final rewards = Rewards.fromJson(json);

      expect(rewards.best(BestKind.fastest1k)!.value, 298);
      expect(rewards.best(BestKind.fastest1k)!.unit, 's');
      expect(rewards.best(BestKind.longestRun)!.value, 8200);
      expect(rewards.best(BestKind.heaviestLift)!.label, 'Squat');
      expect(rewards.best(BestKind.fastest10k), isNull);
      expect(rewards.bestsSet, 5);
    });

    test('the next badge counts what is left', () {
      final rewards = Rewards.fromJson(json);
      final badge = rewards.nextBadge!;

      expect(badge.id, 'runs50');
      expect(badge.have, 42);
      expect(badge.need, 50);
      expect(badge.unit, 'workouts');
      expect(badge.remaining, 8);
      expect(rewards.badges.earned, 9);
      expect(rewards.badges.total, 24);
    });

    test('a best kind the app does not draw parses without a kind', () {
      final rewards = Rewards.fromJson({
        'week': {'count': 0, 'goal': 3},
        'streak': {'current': 0},
        'bests': [
          {'kind': 'longestSwim', 'value': 900},
        ],
        'badges': {'earned': 0, 'total': 24},
      });

      expect(rewards.bests.single.kind, isNull);
      expect(rewards.best(BestKind.longestRun), isNull);
      expect(rewards.bestsSet, 0);
      expect(rewards.nextBadge, isNull);
      expect(rewards.streak.best, isNull);
    });

    test('round trips the fixture without losing a key', () {
      final rewards = Rewards.fromJson(json);

      expect(Rewards.fromJson(rewards.toJson()).toJson(), rewards.toJson());
    });
  });
}
