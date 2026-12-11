import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_goal_controller.dart';

import '../sleep_plan_test_support.dart';

const GoalLimits _limits = GoalLimits(
  steps: GoalLimit(min: 1000, max: 50000, step: 500),
  sleepMin: GoalLimit(min: 300, max: 720, step: 15),
  activeHours: GoalLimit(min: 1, max: 24, step: 1),
  workoutsPerWeek: GoalLimit(min: 1, max: 14, step: 1),
  activeKcal: GoalLimit(min: 100, max: 2000, step: 50),
);

Goals _goals({
  int? sleepMin = 465,
  int? steps = 11000,
  int? activeHours = 10,
  int? workoutsPerWeek = 4,
  int? activeKcal = 400,
  GoalSuggestions? suggested,
}) => Goals(
  limits: _limits,
  steps: steps,
  sleepMin: sleepMin,
  activeHours: activeHours,
  workoutsPerWeek: workoutsPerWeek,
  activeKcal: activeKcal,
  suggested: suggested,
);

void main() {
  late MockGoalsService goals;
  late MockProfileService profile;

  setUpAll(() {
    registerFallbackValue(
      const GoalTargets(
        steps: 1000,
        sleepMin: 300,
        activeHours: 1,
        workoutsPerWeek: 1,
        activeKcal: 100,
      ),
    );
  });

  setUp(() {
    goals = MockGoalsService();
    profile = MockProfileService();
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => profileFixture(
        sleepNeedMin: 480,
        sleepNeedSource: 'age',
        sleepNeedAgeRangeMin: 420,
        sleepNeedAgeRangeMax: 540,
      ),
    );
  });

  SleepGoalController newController() => SleepGoalController(
    goals: goals,
    profile: profile,
    today: () => sleepToday,
  );

  Future<SleepGoalController> loaded(Goals stored) async {
    when(() => goals.fetch()).thenAnswer((_) async => stored);
    final controller = newController();
    await controller.load();
    return controller;
  }

  test('starts loading', () {
    expect(newController().loading, isTrue);
  });

  test('a stored goal seeds the wheels', () async {
    final controller = await loaded(_goals());

    expect(controller.loading, isFalse);
    expect(controller.state, SleepGoalState.wheels);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.wheelMin, 465);
    expect(controller.draftMin.value, 465);
    expect(controller.goalMin, 465);
    expect(controller.needMin, 480);
    expect(controller.overNeedMin, -15);
    expect(controller.ageYears, 36);
    expect(controller.ageRangeMin, 420);
    expect(controller.ageRangeMax, 540);
    expect(controller.limit!.step, 15);
    expect(controller.canSave, isTrue);
  });

  test('no stored goal seeds from the need', () async {
    final controller = await loaded(_goals(sleepMin: null));

    expect(controller.state, SleepGoalState.wheels);
    expect(controller.wheelMin, 480);
    expect(controller.overNeedMin, 0);
    expect(controller.canSave, isTrue);
  });

  test('the wheel steps by the goal range and stays inside it', () async {
    final controller = await loaded(_goals());

    controller.step(1);
    expect(controller.wheelMin, 480);
    expect(controller.overNeedMin, 0);

    controller.setDraft(300);
    controller.step(-1);
    expect(controller.wheelMin, 300);
  });

  test('the need from age view is its own state', () async {
    final controller = await loaded(_goals());

    controller.openNeedFromAge();
    expect(controller.state, SleepGoalState.needFromAge);

    controller.closeNeedFromAge();
    expect(controller.state, SleepGoalState.wheels);
  });

  test('a save reports the saving state until it lands', () async {
    final controller = await loaded(_goals());
    clearInteractions(goals);
    final sent = Completer<void>();
    when(() => goals.fetch()).thenAnswer((_) async => _goals());
    when(() => goals.save(any())).thenAnswer((_) => sent.future);

    final saving = controller.save();

    expect(controller.state, SleepGoalState.saving);

    sent.complete();
    expect(await saving, 465);
    expect(controller.state, SleepGoalState.saved);
  });

  test('a save sends every target with the sleep goal changed', () async {
    final controller = await loaded(_goals());
    clearInteractions(goals);
    when(() => goals.fetch()).thenAnswer((_) async => _goals(steps: 12000));
    when(() => goals.save(any())).thenAnswer((_) async {});

    expect(await controller.save(), 465);

    final targets =
        verify(() => goals.save(captureAny())).captured.single as GoalTargets;
    expect(targets.sleepMin, 465);
    expect(targets.steps, 12000);
    expect(targets.activeHours, 10);
    expect(targets.workoutsPerWeek, 4);
    expect(targets.activeKcal, 400);
    expect(controller.goalMin, 465);
    expect(controller.state, SleepGoalState.saved);
  });

  test('a failed save keeps the draft for Retry', () async {
    final controller = await loaded(_goals());
    controller.setDraft(480);
    when(() => goals.fetch()).thenAnswer((_) async => _goals());
    when(() => goals.save(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );

    expect(await controller.save(), isNull);

    expect(controller.state, SleepGoalState.saveFailed);
    expect(controller.draftMin.value, 480);
    expect(controller.canSave, isTrue);
    expect(controller.saveError.value, isA<ApiException>());
  });

  test('a second save while one is in flight is ignored', () async {
    final controller = await loaded(_goals());
    clearInteractions(goals);
    final read = Completer<Goals>();
    when(() => goals.fetch()).thenAnswer((_) => read.future);
    when(() => goals.save(any())).thenAnswer((_) async {});

    final first = controller.save();
    final second = await controller.save();

    expect(second, isNull);
    expect(controller.state, SleepGoalState.saving);

    read.complete(_goals());
    expect(await first, 465);
    verify(() => goals.fetch()).called(1);
    verify(() => goals.save(any())).called(1);
  });

  test('a save sets the goal when none is stored', () async {
    final controller = await loaded(_goals(sleepMin: null));
    clearInteractions(goals);
    when(() => goals.fetch()).thenAnswer((_) async => _goals(sleepMin: null));
    when(() => goals.save(any())).thenAnswer((_) async {});

    expect(await controller.save(), 480);

    final targets =
        verify(() => goals.save(captureAny())).captured.single as GoalTargets;
    expect(targets.sleepMin, 480);
    expect(controller.goalMin, 480);
  });

  test('Save waits while another goal is still unset', () async {
    final controller = await loaded(_goals(activeHours: null));
    clearInteractions(goals);

    expect(controller.canSave, isFalse);
    expect(await controller.save(), isNull);
    expect(controller.state, SleepGoalState.wheels);
    verifyNever(() => goals.save(any()));
  });

  test('a failed goals read blocks Save and shows the failed state', () async {
    when(() => goals.fetch()).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.state, SleepGoalState.saveFailed);
    expect(controller.canSave, isFalse);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a profile failure leaves the need out', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = await loaded(_goals());

    expect(controller.state, SleepGoalState.wheels);
    expect(controller.needMin, isNull);
    expect(controller.overNeedMin, isNull);
    expect(controller.canSave, isTrue);
  });

  test('Retry reads the goals again after a failed read', () async {
    var attempts = 0;
    when(() => goals.fetch()).thenAnswer((_) async {
      attempts += 1;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        );
      }
      return _goals();
    });
    final controller = newController();
    await controller.load();
    expect(controller.state, SleepGoalState.saveFailed);

    expect(await controller.retry(), isNull);

    expect(controller.state, SleepGoalState.wheels);
    expect(controller.wheelMin, 465);
  });

  test('Retry sends the draft again after a failed save', () async {
    final controller = await loaded(_goals());
    var attempts = 0;
    when(() => goals.fetch()).thenAnswer((_) async => _goals());
    when(() => goals.save(any())).thenAnswer((_) async {
      attempts += 1;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        );
      }
    });

    expect(await controller.save(), isNull);
    expect(await controller.retry(), 465);
    expect(controller.state, SleepGoalState.saved);
  });

  test('the age stays out without a birth date', () async {
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails(sleepNeedMin: 450));
    final controller = await loaded(_goals());

    expect(controller.ageYears, isNull);
    expect(controller.ageRangeMin, isNull);
    expect(controller.wheelMin, 465);
  });
}
