import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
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

GoalTargets _targets({
  int steps = 11000,
  int sleepMin = 465,
  int activeHours = 10,
  int workoutsPerWeek = 4,
  int activeKcal = 400,
}) => GoalTargets(
  steps: steps,
  sleepMin: sleepMin,
  activeHours: activeHours,
  workoutsPerWeek: workoutsPerWeek,
  activeKcal: activeKcal,
);

void main() {
  late MockGoalsService goals;
  late MockProfileService profile;
  late ConnectivityState connectivity;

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
    registerFallbackValue(<GoalKind, int>{});
  });

  setUp(() {
    goals = MockGoalsService();
    profile = MockProfileService();
    when(() => profile.showingPhoneCopy).thenReturn(false.obs);
    connectivity = ConnectivityState();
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
    connectivity: connectivity,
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
    final sent = Completer<GoalTargets>();
    when(() => goals.update(any())).thenAnswer((_) => sent.future);

    final saving = controller.save();

    expect(controller.state, SleepGoalState.saving);

    sent.complete(_targets());
    expect(await saving, 465);
    expect(controller.state, SleepGoalState.saved);
  });

  test('a save sends only the sleep goal as a change', () async {
    final controller = await loaded(_goals());
    clearInteractions(goals);
    when(
      () => goals.update(any()),
    ).thenAnswer((_) async => _targets(steps: 12000));

    expect(await controller.save(), 465);

    final changes =
        verify(() => goals.update(captureAny())).captured.single
            as Map<GoalKind, int>;
    expect(changes, {GoalKind.sleepMin: 465});
    expect(controller.goalMin, 465);
    expect(controller.goals.value?.steps, 12000);
    expect(controller.state, SleepGoalState.saved);
  });

  test('a failed save keeps the draft for Retry', () async {
    final controller = await loaded(_goals());
    controller.setDraft(480);
    when(() => goals.update(any())).thenThrow(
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
    final read = Completer<GoalTargets>();
    when(() => goals.update(any())).thenAnswer((_) => read.future);

    final first = controller.save();
    final second = await controller.save();

    expect(second, isNull);
    expect(controller.state, SleepGoalState.saving);

    read.complete(_targets());
    expect(await first, 465);
    verify(() => goals.update(any())).called(1);
  });

  test('a save sets the goal when none is stored', () async {
    final controller = await loaded(_goals(sleepMin: null));
    clearInteractions(goals);
    when(
      () => goals.update(any()),
    ).thenAnswer((_) async => _targets(sleepMin: 480));

    expect(await controller.save(), 480);

    final changes =
        verify(() => goals.update(captureAny())).captured.single
            as Map<GoalKind, int>;
    expect(changes, {GoalKind.sleepMin: 480});
    expect(controller.goalMin, 480);
  });

  test('Save waits while another goal is still unset', () async {
    final controller = await loaded(_goals(activeHours: null));
    clearInteractions(goals);

    expect(controller.canSave, isFalse);
    expect(await controller.save(), isNull);
    expect(controller.state, SleepGoalState.wheels);
    verifyNever(() => goals.update(any()));
  });

  test('a failed goals read blocks Save and shows the failed state', () async {
    when(() => goals.fetch()).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.state, SleepGoalState.loadFailed);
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
    expect(controller.state, SleepGoalState.loadFailed);

    expect(await controller.retry(), isNull);

    expect(controller.state, SleepGoalState.wheels);
    expect(controller.wheelMin, 465);
  });

  test('Retry sends the same sleep goal again after a failed save', () async {
    final controller = await loaded(_goals());
    var attempts = 0;
    when(() => goals.update(any())).thenAnswer((_) async {
      attempts += 1;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        );
      }
      return _targets();
    });

    expect(await controller.save(), isNull);
    expect(await controller.retry(), 465);
    expect(controller.state, SleepGoalState.saved);
    final changes = verify(() => goals.update(captureAny())).captured;
    expect(changes, [
      {GoalKind.sleepMin: 465},
      {GoalKind.sleepMin: 465},
    ]);
  });

  test('an older load never replaces a newer one', () async {
    final firstGoals = Completer<Goals>();
    final secondGoals = Completer<Goals>();
    var calls = 0;
    when(
      () => goals.fetch(),
    ).thenAnswer((_) => (calls++ == 0 ? firstGoals : secondGoals).future);
    final controller = newController();

    final first = controller.load();
    final second = controller.load();

    secondGoals.complete(_goals(sleepMin: 500));
    await second;
    expect(controller.goalMin, 500);
    expect(controller.draftMin.value, 500);

    firstGoals.complete(_goals(sleepMin: 400));
    await first;
    expect(controller.goalMin, 500);
    expect(controller.draftMin.value, 500);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a stale failed read does not fail a newer load', () async {
    final firstGoals = Completer<Goals>();
    final secondGoals = Completer<Goals>();
    var calls = 0;
    when(
      () => goals.fetch(),
    ).thenAnswer((_) => (calls++ == 0 ? firstGoals : secondGoals).future);
    final controller = newController();

    final first = controller.load();
    final second = controller.load();

    secondGoals.complete(_goals());
    await second;
    expect(controller.status.value, LoadStatus.ready);

    firstGoals.completeError(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    await first;
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.goalMin, 465);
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

  group('offline and failed reads', () {
    test('a saved copy loads as offline and blocks Save', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 11, 30, 5));
      final controller = await loaded(_goals());

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.state, SleepGoalState.offline);
      expect(controller.wheelMin, 465);
      expect(controller.canSave, isFalse);

      expect(await controller.save(), isNull);

      verifyNever(() => goals.update(any()));
    });

    test('the phone profile is a failed load, not a saved copy', () async {
      when(() => profile.showingPhoneCopy).thenReturn(true.obs);
      connectivity.markPhoneCopy();
      final controller = await loaded(_goals());

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.offline.value, isFalse);
      expect(controller.state, SleepGoalState.loadFailed);
      expect(controller.canSave, isFalse);
    });

    test('a read from the server is not offline', () async {
      final controller = await loaded(_goals());

      expect(controller.offline.value, isFalse);
      expect(controller.state, SleepGoalState.wheels);
      expect(controller.canSave, isTrue);
    });

    test('the need view stays reachable from the saved copy', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 11, 30, 5));
      final controller = await loaded(_goals());

      controller.openNeedFromAge();

      expect(controller.state, SleepGoalState.needFromAge);
    });

    for (final failure in <String, Object>{
      'a 404': const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/goals',
        statusCode: 404,
      ),
      'a 405': const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/goals',
        statusCode: 405,
      ),
      'a network failure with no saved copy': DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/goals'),
        reason: 'offline',
      ),
    }.entries) {
      test('${failure.key} is a failed load, never a fallback', () async {
        when(() => goals.fetch()).thenThrow(failure.value);
        final controller = newController();

        await controller.load();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.state, SleepGoalState.loadFailed);
        expect(controller.canSave, isFalse);
      });
    }

    test('Retry from the saved copy loads the served goals', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 11, 30, 5));
      final controller = await loaded(_goals());
      expect(controller.state, SleepGoalState.offline);

      when(() => goals.fetch()).thenAnswer((_) async {
        connectivity.markNetworkReply();
        return _goals(sleepMin: 480);
      });
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.state, SleepGoalState.wheels);
      expect(controller.wheelMin, 480);
      expect(controller.canSave, isTrue);
    });

    test('a stale saved copy does not replace a newer served read', () async {
      final firstGoals = Completer<Goals>();
      final secondGoals = Completer<Goals>();
      var calls = 0;
      when(
        () => goals.fetch(),
      ).thenAnswer((_) => (calls++ == 0 ? firstGoals : secondGoals).future);
      final controller = newController();

      final first = controller.load();
      final second = controller.load();
      secondGoals.complete(_goals(sleepMin: 480));
      await second;
      connectivity.markSavedCopy(DateTime.utc(2026, 11, 30, 5));
      firstGoals.complete(_goals(sleepMin: 300));
      await first;

      expect(controller.goalMin, 480);
      expect(controller.offline.value, isFalse);
      expect(controller.state, SleepGoalState.wheels);
    });
  });
}
