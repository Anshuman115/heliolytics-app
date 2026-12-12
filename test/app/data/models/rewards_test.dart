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

    test('a kind carries its API value', () {
      expect(BestKind.fastest5k.wire, 'fastest5k');
      expect(BestKind.mostSteps.wire, 'mostSteps');
    });
  });

  group('Badges', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/badges.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses an earned badge and a locked one', () {
      final badges = Badges.fromJson(json);
      final earned = badges.inGroup(BadgeGroup.firsts).first;
      final locked = badges
          .inGroup(BadgeGroup.milestones)
          .firstWhere((badge) => !badge.isEarned);

      expect(earned.id, 'activity');
      expect(earned.isEarned, isTrue);
      expect(earned.earnedAt, DateTime.utc(2026, 9, 1, 6));
      expect(earned.name, 'First workout');
      expect(earned.how, 'Record one workout');
      expect(earned.icon, 'activity');
      expect(locked.isEarned, isFalse);
      expect(locked.earnedAt, isNull);
      expect(locked.have, 32);
      expect(locked.need, 50);
      expect(locked.unit, 'workouts');
      expect(locked.label, '50×');
      final distance = badges.badges.firstWhere((badge) => badge.id == 'flag');
      expect(distance.measuredBy, 'Measured by phone GPS');
      expect(earned.measuredBy, isNull);
    });

    test('counts the earned badges against all of them', () {
      final progress = Badges.fromJson(json).progress;

      expect(progress.earned, 9);
      expect(progress.total, 24);
    });

    test('an unknown group parses as null and still counts', () {
      final badges = Badges.fromJson({
        'badges': [
          {
            'id': 'firstRun',
            'group': 'firsts',
            'earnedAt': '2026-10-02T07:10:00Z',
          },
          {'id': 'swim10', 'group': 'swims', 'have': 2, 'need': 10},
        ],
      });

      expect(badges.badges.last.group, isNull);
      expect(badges.inGroup(BadgeGroup.firsts), hasLength(1));
      expect(badges.progress.earned, 1);
      expect(badges.progress.total, 2);
    });

    test('a chip is earned, close or locked', () {
      Badge chip({DateTime? earnedAt, int? have, int? need}) => Badge(
        id: 'b',
        group: BadgeGroup.firsts,
        earnedAt: earnedAt,
        have: have,
        need: need,
      );

      expect(
        chip(earnedAt: DateTime.utc(2026)).chipState,
        BadgeChipState.earned,
      );
      expect(chip(have: 7, need: 10).chipState, BadgeChipState.close);
      expect(chip(have: null, need: 10).chipState, BadgeChipState.locked);
      expect(chip(have: 7, need: null).chipState, BadgeChipState.locked);
      expect(chip(have: 0, need: 10).chipState, BadgeChipState.locked);
      expect(chip(have: 10, need: 10).chipState, BadgeChipState.locked);
    });

    test('round trips the fixture without losing a key', () {
      final badges = Badges.fromJson(json);

      expect(Badges.fromJson(badges.toJson()).toJson(), badges.toJson());
    });
  });

  group('PersonalBest route', () {
    test('parses the single best fixture', () {
      final json =
          jsonDecode(
                File(
                  'assets/fixtures/routes/bests-kind.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;

      final best = PersonalBest.fromJson(json);

      expect(best.kind, BestKind.longestRun);
      expect(best.value, 10200);
      expect(best.unit, 'm');
      expect(best.dayKey, '2026-12-04');
      expect(best.activityId, 'act_00Z');
      expect(best.how, 'Quickest 5 km inside any run');
      expect(best.isSet, isTrue);
    });
  });
}
