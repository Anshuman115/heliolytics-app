import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';

import '../goals_test_support.dart';

void main() {
  late MockRewardsService rewardsService;
  late MockGoalsService goalsService;
  late MockNotesService notesService;
  late ConnectivityState connectivity;

  setUp(() {
    rewardsService = MockRewardsService();
    goalsService = MockGoalsService();
    notesService = MockNotesService();
    connectivity = ConnectivityState();
    when(() => notesService.fetchDay(goalsToday)).thenAnswer(
      (_) async => const DayNotes(
        dayKey: goalsToday,
        notes: {GoalsAndBestsController.noteSlot: 'six weeks steady'},
      ),
    );
    when(() => goalsService.fetch()).thenAnswer((_) async => goals());
  });

  GoalsAndBestsController newController() => GoalsAndBestsController(
    rewards: rewardsService,
    goals: goalsService,
    notes: notesService,
    connectivity: connectivity,
    today: () => goalsToday,
  );

  Future<GoalsAndBestsController> loaded(Rewards value) async {
    when(() => rewardsService.fetch()).thenAnswer((_) async => value);
    final controller = newController();
    await controller.load();
    return controller;
  }

  test('starts in loading', () {
    expect(newController().pageState, GoalsAndBestsPageState.loading);
  });

  test('the week, streak and bests read as weekAndBests', () async {
    final controller = await loaded(rewards());

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
    expect(controller.weekCount, 3);
    expect(controller.weekGoal, 4);
    expect(controller.weekLeft, 1);
    expect(controller.goalDotsFilled, 3);
  });

  test('the week strip marks the days with a workout', () async {
    final controller = await loaded(rewards());

    expect(controller.todayIndex, 5);
    expect(controller.weekDots, [true, false, true, false, true, false, false]);
  });

  test('a Monday rings the first day of the week', () async {
    when(() => rewardsService.fetch()).thenAnswer((_) async => rewards());
    final controller = GoalsAndBestsController(
      rewards: rewardsService,
      goals: goalsService,
      notes: notesService,
      connectivity: connectivity,
      today: () => goalsMonday,
    );

    await controller.load();

    expect(controller.todayIndex, 0);
    expect(controller.weekDots.first, isTrue);
  });

  test('the streak strip fills the weeks that met the goal', () async {
    final controller = await loaded(rewards());

    expect(controller.streakWeeks, 6);
    expect(controller.bestStreak, 9);
    expect(controller.streakDots, hasLength(12));
    expect(controller.thisWeekSlot, 11);
    expect(controller.streakDots, [
      true,
      true,
      false,
      true,
      false,
      true,
      true,
      true,
      true,
      true,
      true,
      false,
    ]);
  });

  test('an empty streak still draws twelve weeks', () async {
    final controller = await loaded(
      rewards(current: 0, bestStreak: null, weeks: const []),
    );

    expect(controller.streakWeeks, 0);
    expect(controller.bestStreak, isNull);
    expect(controller.streakDots, everyElement(isFalse));
    expect(controller.streakDots, hasLength(12));
  });

  test('the bests, the next badge and the badge count read through', () async {
    final controller = await loaded(rewards());

    expect(controller.bestsSet, 5);
    expect(controller.best(BestKind.fastest1k)!.value, 298);
    expect(controller.best(BestKind.heaviestLift)!.label, 'Squat');
    expect(controller.best(BestKind.fastest10k), isNull);
    expect(controller.nextBadge?.id, 'runs50');
    expect(controller.nextBadgeLeft, 8);
    expect(controller.badgesEarned, 9);
    expect(controller.badgesTotal, 24);
    expect(controller.weeklyWorkoutGoal, 4);
  });

  test('no workout this week and no best is empty', () async {
    final controller = await loaded(rewards(count: 0, bests: const []));

    expect(controller.pageState, GoalsAndBestsPageState.empty);
    expect(controller.weekLeft, 4);
    expect(controller.bestsSet, 0);
  });

  test('a best set with no workout this week is not empty', () async {
    final controller = await loaded(
      rewards(count: 0, bests: [bestEntry(BestKind.longestRun, 8200)]),
    );

    expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
  });

  test('a workout this week with no best is not empty', () async {
    final controller = await loaded(rewards(bests: const []));

    expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
  });

  test('a saved copy reads as offline and keeps the numbers', () async {
    final savedAt = DateTime.utc(2026, 11, 29, 4, 30);
    connectivity.markSavedCopy(savedAt);

    final controller = await loaded(rewards());

    expect(controller.pageState, GoalsAndBestsPageState.offline);
    expect(controller.offline, isTrue);
    expect(controller.savedCopyAt, savedAt);
    expect(controller.weekCount, 3);
  });

  test('the about sheet sits over the page', () async {
    final controller = await loaded(rewards());

    controller.openInfo();
    expect(controller.pageState, GoalsAndBestsPageState.aboutSheet);

    controller.closeInfo();
    expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
  });

  test('the about sheet wins over the offline banner', () async {
    connectivity.markSavedCopy(DateTime.utc(2026, 11, 29, 4, 30));
    final controller = await loaded(rewards());

    controller.openInfo();

    expect(controller.pageState, GoalsAndBestsPageState.aboutSheet);
  });

  test('a missing API configuration maps to failed', () async {
    when(() => rewardsService.fetch()).thenThrow(
      const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/rewards',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.pageState, GoalsAndBestsPageState.failed);
  });

  test('a server error maps to failed', () async {
    when(() => rewardsService.fetch()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/rewards',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.pageState, GoalsAndBestsPageState.failed);
  });

  test(
    'a failed goals read leaves the link value null and the page loads',
    () async {
      when(() => goalsService.fetch()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        ),
      );

      final controller = await loaded(rewards());

      expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
      expect(controller.weeklyWorkoutGoal, isNull);
    },
  );

  test('a failed notes read leaves the note null and the page loads', () async {
    when(() => notesService.fetchDay(goalsToday)).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/notes'),
    );

    final controller = await loaded(rewards());

    expect(controller.pageState, GoalsAndBestsPageState.weekAndBests);
    expect(controller.note, isNull);
  });

  test('reads the hand note for the row slot', () async {
    final controller = await loaded(rewards());

    expect(controller.note, 'six weeks steady');
    verify(() => notesService.fetchDay(goalsToday)).called(1);
  });
}
