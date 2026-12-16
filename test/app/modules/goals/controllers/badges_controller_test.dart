import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/goals/controllers/badges_controller.dart';

import '../badges_test_support.dart';
import '../goals_test_support.dart';

final _seen = DateTime.utc(2026, 11, 1);

void main() {
  late MockRewardsService rewardsService;
  late MockBadgeSeenStorage seen;

  setUpAll(() {
    registerFallbackValue(DateTime.utc(2026));
  });

  setUp(() {
    rewardsService = MockRewardsService();
    seen = MockBadgeSeenStorage();
    when(() => seen.read()).thenAnswer((_) async => _seen);
    when(() => seen.save(any())).thenAnswer((_) async {});
  });

  BadgesController newController() =>
      BadgesController(rewards: rewardsService, seen: seen);

  Future<BadgesController> loaded(Badges value, {DateTime? lastSeen}) async {
    when(() => rewardsService.fetchBadges()).thenAnswer((_) async => value);
    when(() => seen.read()).thenAnswer((_) async => lastSeen ?? _seen);
    final controller = newController();
    await controller.load();
    return controller;
  }

  group('states', () {
    test('nothing loaded yet reads loading', () {
      when(
        () => rewardsService.fetchBadges(),
      ).thenAnswer((_) => Completer<Badges>().future);

      expect(newController().state, BadgesPageState.loading);
    });

    test('a load with no earlier list reads failed', () async {
      when(() => rewardsService.fetchBadges()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/badges',
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.state, BadgesPageState.failed);
      expect(controller.loadFailed.value, isTrue);
    });

    test('a loaded list reads groups', () async {
      final controller = await loaded(openPencilBadges());

      expect(controller.state, BadgesPageState.groups);
      expect(controller.loadFailed.value, isFalse);
    });

    test(
      'an earned badge reads badgeSheet and a locked one lockedSheet',
      () async {
        final controller = await loaded(openPencilBadges());

        controller.openBadge('activity');
        expect(controller.state, BadgesPageState.badgeSheet);

        controller.openBadge('route');
        expect(controller.state, BadgesPageState.lockedSheet);
        expect(controller.openBadgeId.value, 'route');

        controller.closeSheet();
        expect(controller.state, BadgesPageState.groups);
      },
    );

    test('an unknown badge id opens nothing', () async {
      final controller = await loaded(openPencilBadges());

      controller.openBadge('nope');

      expect(controller.openBadgeId.value, isNull);
      expect(controller.openBadgeValue, isNull);
      expect(controller.state, BadgesPageState.groups);
    });

    test('a failure after a good load keeps the list', () async {
      final controller = await loaded(openPencilBadges());
      when(() => rewardsService.fetchBadges()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/badges',
        ),
      );

      await controller.load();

      expect(controller.state, BadgesPageState.groups);
      expect(controller.loadFailed.value, isTrue);
      expect(controller.earnedCount, 7);
    });
  });

  group('counts', () {
    test('hero and group counts come from the list', () async {
      final controller = await loaded(openPencilBadges());

      expect(controller.earnedCount, 7);
      expect(controller.totalCount, 10);
      expect(controller.groupEarned(BadgeGroup.firsts), 6);
      expect(controller.groupTotal(BadgeGroup.firsts), 6);
      expect(controller.groupEarned(BadgeGroup.milestones), 0);
      expect(controller.groupTotal(BadgeGroup.milestones), 2);
      expect(controller.groupEarned(BadgeGroup.streaks), 1);
      expect(controller.groupTotal(BadgeGroup.streaks), 2);
    });

    test('groups keep only groups with badges, in OpenPencil order', () async {
      final controller = await loaded(
        Badges(
          badges: [
            badge(
              '4w',
              group: BadgeGroup.streaks,
              earnedAt: DateTime.utc(2026),
            ),
            badge('activity'),
          ],
        ),
      );

      expect(controller.groups, [BadgeGroup.firsts, BadgeGroup.streaks]);
    });
  });

  group('just earned', () {
    test('the first visit ever marks none', () async {
      final controller = await loaded(openPencilBadges(), lastSeen: null);

      expect(controller.justEarned, isEmpty);
      expect(controller.toastBadge.value, isNull);
      expect(controller.showToast, isFalse);
      verifyNever(() => seen.save(any()));
    });

    test('an older seen time marks every newer badge, newest first', () async {
      final controller = await loaded(
        openPencilBadges(),
        lastSeen: DateTime.utc(2026, 9, 2),
      );

      expect(controller.justEarned.map((b) => b.id), [
        'target',
        'dumbbell',
        'house',
        'flag',
      ]);
      expect(controller.toastBadge.value?.id, 'target');
      expect(controller.showToast, isTrue);
    });

    test(
      'a badge earned exactly at the seen time is not just earned',
      () async {
        final controller = await loaded(
          openPencilBadges(),
          lastSeen: DateTime.utc(2026, 9, 6),
        );

        expect(controller.justEarned, isEmpty);
      },
    );

    test('a newer seen time marks none', () async {
      final controller = await loaded(
        openPencilBadges(),
        lastSeen: DateTime.utc(2026, 10, 1),
      );

      expect(controller.justEarned, isEmpty);
      verifyNever(() => seen.save(any()));
    });

    test(
      'the newest earned time is saved after just earned is computed',
      () async {
        final order = <String>[];
        when(() => seen.save(any())).thenAnswer((_) async {
          order.add('save');
        });
        when(() => rewardsService.fetchBadges()).thenAnswer(
          (_) async => Badges(
            badges: [badge('activity', earnedAt: DateTime.utc(2026, 9))],
          ),
        );
        when(() => seen.read()).thenAnswer((_) async => DateTime.utc(2026, 8));
        final controller = newController();

        await controller.load();
        order.add('after load');

        expect(controller.toastBadge.value?.id, 'activity');
        expect(order, ['save', 'after load']);
        final saved = verify(() => seen.save(captureAny())).captured.single;
        expect(saved, DateTime.utc(2026, 9));
      },
    );

    test('a null seen time reads as the first visit', () async {
      when(
        () => rewardsService.fetchBadges(),
      ).thenAnswer((_) async => openPencilBadges());
      when(() => seen.read()).thenAnswer((_) async => null);
      final controller = newController();

      await controller.load();

      expect(controller.lastSeen.value, isNull);
      expect(controller.toastBadge.value, isNull);
    });

    test(
      'dismissing the toast hides it and keeps the just-earned marks',
      () async {
        final controller = await loaded(
          openPencilBadges(),
          lastSeen: DateTime.utc(2026, 9, 2),
        );

        controller.dismissToast();

        expect(controller.showToast, isFalse);
        expect(controller.justEarned, isNotEmpty);
      },
    );
  });

  group('request order', () {
    test('a stale load reply is dropped', () async {
      final first = Completer<Badges>();
      final second = Completer<Badges>();
      var calls = 0;
      when(
        () => rewardsService.fetchBadges(),
      ).thenAnswer((_) => (calls++ == 0) ? first.future : second.future);
      final controller = newController();

      final firstLoad = controller.load();
      final secondLoad = controller.load();
      second.complete(Badges(badges: [badge('activity')]));
      await secondLoad;
      first.complete(Badges(badges: [badge('old')]));
      await firstLoad;

      expect(controller.badges.value?.badges.single.id, 'activity');
    });

    test('retry repeats the same read', () async {
      final controller = await loaded(openPencilBadges());

      controller.retry();
      await pumpEventQueue();

      verify(() => rewardsService.fetchBadges()).called(2);
      verify(() => seen.read()).called(2);
    });
  });

  test('a missing configuration with a list keeps the list', () async {
    final controller = await loaded(openPencilBadges());
    when(() => rewardsService.fetchBadges()).thenThrow(
      const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/badges',
      ),
    );

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.state, BadgesPageState.groups);
    expect(controller.earnedCount, 7);
  });
}
