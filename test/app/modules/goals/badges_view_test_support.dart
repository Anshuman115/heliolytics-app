import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/goals/controllers/badges_controller.dart';
import 'package:heliolytics/app/modules/goals/views/badges_view.dart';

import 'badges_test_support.dart';
import 'goals_test_support.dart';

Badge _badge(
  String id,
  BadgeGroup group, {
  String? name,
  String? how,
  String? icon,
  String? label,
  DateTime? earnedAt,
  int? have,
  int? need,
  String? unit,
  String? measuredBy,
}) => Badge(
  id: id,
  group: group,
  name: name,
  how: how,
  icon: icon,
  label: label,
  earnedAt: earnedAt,
  have: have,
  need: need,
  unit: unit,
  measuredBy: measuredBy,
);

/// The 24 badges the OpenPencil frames draw: nine earned, six of twelve in firsts,
/// two of eight in milestones and one of four in streaks.
Badges openPencilCatalog({bool routeEarned = false, int workouts100Have = 0}) =>
    Badges(
      badges: [
        _badge(
          'activity',
          BadgeGroup.firsts,
          name: 'First workout',
          how: 'Record one workout',
          icon: 'activity',
          earnedAt: DateTime.utc(2026, 9, 1, 6),
          have: 1,
          need: 1,
          unit: 'workout',
        ),
        _badge(
          'footprints',
          BadgeGroup.firsts,
          name: 'First run',
          how: 'Run once',
          icon: 'footprints',
          earnedAt: DateTime.utc(2026, 9, 2, 6),
          measuredBy: 'Measured by phone GPS',
          have: 1,
          need: 1,
          unit: 'run',
        ),
        _badge(
          'flag',
          BadgeGroup.firsts,
          name: 'First 5 km run',
          how: 'Run 5 km in one go',
          icon: 'flag',
          earnedAt: DateTime.utc(2026, 11, 12, 7, 10),
          measuredBy: 'Measured by phone GPS',
          have: 1,
          need: 1,
          unit: 'run',
        ),
        _badge(
          'house',
          BadgeGroup.firsts,
          name: 'First full week',
          how: 'Wear the strap seven days',
          icon: 'house',
          earnedAt: DateTime.utc(2026, 9, 4, 6),
          have: 1,
          need: 1,
          unit: 'week',
        ),
        _badge(
          'dumbbell',
          BadgeGroup.firsts,
          name: 'First lift',
          how: 'Record one strength set',
          icon: 'dumbbell',
          earnedAt: DateTime.utc(2026, 9, 5, 6),
          have: 1,
          need: 1,
          unit: 'lift',
        ),
        _badge(
          'target',
          BadgeGroup.firsts,
          name: 'First check-in',
          how: 'Answer the morning check-in',
          icon: 'target',
          earnedAt: DateTime.utc(2026, 9, 6, 6),
          have: 1,
          need: 1,
          unit: 'check-in',
        ),
        routeEarned
            ? _badge(
                'route',
                BadgeGroup.firsts,
                name: 'First 10 km run',
                how: 'Run 10 km in one go',
                icon: 'route',
                earnedAt: DateTime.utc(2026, 11, 20, 7),
                measuredBy: 'Measured by phone GPS',
                have: 1,
                need: 1,
                unit: 'run',
              )
            : _badge(
                'route',
                BadgeGroup.firsts,
                name: 'Five routes',
                how: 'Record five runs with a route',
                icon: 'route',
                measuredBy: 'Measured by phone GPS',
                have: 3,
                need: 5,
                unit: 'routes',
              ),
        _badge(
          'trending-up',
          BadgeGroup.firsts,
          name: 'Four better weeks',
          how: 'Improve recovery four weeks in a row',
          icon: 'trending-up',
          have: 2,
          need: 4,
          unit: 'weeks',
        ),
        _badge(
          'timer',
          BadgeGroup.firsts,
          name: 'One hour',
          how: 'Work out for one hour',
          icon: 'timer',
          have: 0,
          need: 1,
          unit: 'hour',
        ),
        _badge(
          'sunrise',
          BadgeGroup.firsts,
          name: 'Sunrise run',
          how: 'Run before 7 am',
          icon: 'sunrise',
          have: 0,
          need: 1,
          unit: 'run',
        ),
        _badge(
          'mountain',
          BadgeGroup.firsts,
          name: 'Climb 500 m',
          how: 'Climb 500 m in one workout',
          icon: 'mountain',
          have: 0,
          need: 500,
          unit: 'm',
        ),
        _badge(
          'bike',
          BadgeGroup.firsts,
          name: 'First ride',
          how: 'Record one ride',
          icon: 'bike',
          measuredBy: 'Measured by phone GPS',
          have: 0,
          need: 1,
          unit: 'ride',
        ),
        _badge(
          'workouts10',
          BadgeGroup.milestones,
          name: '10 workouts',
          how: 'Workouts of 10 min or more',
          icon: 'dumbbell',
          label: '10×',
          earnedAt: DateTime.utc(2026, 9, 20, 6),
          have: 10,
          need: 10,
          unit: 'workouts',
        ),
        _badge(
          'workouts50',
          BadgeGroup.milestones,
          name: '50 workouts',
          how: 'Workouts of 10 min or more',
          label: '50×',
          have: 32,
          need: 50,
          unit: 'workouts',
        ),
        _badge(
          'workouts100',
          BadgeGroup.milestones,
          name: '100 workouts',
          how: 'Workouts of 10 min or more',
          icon: 'dumbbell',
          label: '100×',
          have: workouts100Have,
          need: 100,
          unit: 'workouts',
        ),
        _badge(
          'workouts500',
          BadgeGroup.milestones,
          name: '500 workouts',
          how: 'Workouts of 10 min or more',
          label: '500×',
          have: 0,
          need: 500,
          unit: 'workouts',
        ),
        _badge(
          'runs100',
          BadgeGroup.milestones,
          name: '100 runs',
          how: 'Runs of any distance',
          label: '100',
          earnedAt: DateTime.utc(2026, 10, 10, 6),
          have: 100,
          need: 100,
          unit: 'runs',
        ),
        _badge(
          'runs500',
          BadgeGroup.milestones,
          name: '500 runs',
          how: 'Runs of any distance',
          label: '500',
          have: 120,
          need: 500,
          unit: 'runs',
        ),
        _badge(
          'km1000',
          BadgeGroup.milestones,
          name: '1,000 km',
          how: 'Run 1,000 km in total',
          label: '1k',
          measuredBy: 'Measured by phone GPS',
          have: 0,
          need: 1000,
          unit: 'km',
        ),
        _badge(
          'km1000000',
          BadgeGroup.milestones,
          name: '1M steps',
          how: 'Take a million steps',
          label: '1M',
          have: 640,
          need: 1000,
          unit: 'km',
        ),
        _badge(
          'streak4w',
          BadgeGroup.streaks,
          name: 'Four week streak',
          how: 'Meet the weekly goal four weeks in a row',
          label: '4w',
          earnedAt: DateTime.utc(2026, 8, 1, 6),
          have: 4,
          need: 4,
          unit: 'weeks',
        ),
        _badge(
          'streak12w',
          BadgeGroup.streaks,
          name: 'Twelve week streak',
          how: 'Meet the weekly goal twelve weeks in a row',
          label: '12w',
          have: 7,
          need: 12,
          unit: 'weeks',
        ),
        _badge(
          'streak26w',
          BadgeGroup.streaks,
          name: 'Half year streak',
          how: 'Meet the weekly goal 26 weeks in a row',
          label: '26w',
          have: 0,
          need: 26,
          unit: 'weeks',
        ),
        _badge(
          'streak52w',
          BadgeGroup.streaks,
          name: 'A year of weeks',
          how: 'Meet the weekly goal 52 weeks in a row',
          label: '52w',
          have: 0,
          need: 52,
          unit: 'weeks',
        ),
      ],
    );

/// The Badges page over two mocked services, for captures and view tests.
class BadgeScreen {
  /// A page whose read never answers, with the state written straight in, so
  /// a capture can open a sheet before the read lands.
  factory BadgeScreen.captured({
    Badges? value,
    DateTime? lastSeen,
    List<Badge> justEarned = const [],
    Badge? toast,
    String? open,
  }) {
    final screen = BadgeScreen(pending: true);
    screen.controller.badges.value = value ?? openPencilCatalog();
    screen.controller.status.value = LoadStatus.ready;
    screen.controller.lastSeen.value = lastSeen;
    if (justEarned.isNotEmpty) {
      screen.controller.justEarned.assignAll(justEarned);
      screen.controller.toastBadge.value = toast;
      screen.controller.toastVisible.value = true;
    }
    if (open != null) screen.controller.openBadge(open);
    return screen;
  }

  BadgeScreen({
    Badges? value,
    DateTime? lastSeen,
    bool pending = false,
    bool fails = false,
  }) {
    if (pending) {
      when(
        () => rewardsService.fetchBadges(),
      ).thenAnswer((_) => Completer<Badges>().future);
    } else if (fails) {
      when(() => rewardsService.fetchBadges()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/badges',
        ),
      );
    } else {
      when(
        () => rewardsService.fetchBadges(),
      ).thenAnswer((_) async => value ?? openPencilCatalog());
    }
    when(() => seen.read()).thenAnswer((_) async => lastSeen);
    when(() => seen.save(any())).thenAnswer((_) async {});
    controller = BadgesController(rewards: rewardsService, seen: seen);
    Get.put<BadgesController>(controller);
  }

  final MockRewardsService rewardsService = MockRewardsService();
  final MockBadgeSeenStorage seen = MockBadgeSeenStorage();
  late final BadgesController controller;

  Widget view() => const BadgesView();
}
