import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_goal_controller.dart';

import '../sleep_plan_test_support.dart';

/// The day the goal frames run on: the profile's age and the goal read.
const String goalToday = '2026-11-30';

const GoalLimits goalLimits = GoalLimits(
  steps: GoalLimit(min: 1000, max: 50000, step: 500),
  sleepMin: GoalLimit(min: 300, max: 720, step: 15),
  activeHours: GoalLimit(min: 1, max: 24, step: 1),
  workoutsPerWeek: GoalLimit(min: 1, max: 14, step: 1),
  activeKcal: GoalLimit(min: 100, max: 2000, step: 50),
);

/// The goals OpenPencil's sheet draws: a stored 8 h sleep goal and the other four
/// stored too, so Save can send the full set.
Goals goalFixture({int? sleepMin = 480}) => Goals(
  limits: goalLimits,
  steps: 11000,
  sleepMin: sleepMin,
  activeHours: 10,
  workoutsPerWeek: 4,
  activeKcal: 450,
);

/// The full target set the fixture's goals hold, with any change applied.
GoalTargets goalTargets({
  int steps = 11000,
  int sleepMin = 480,
  int activeHours = 10,
  int workoutsPerWeek = 4,
  int activeKcal = 450,
}) => GoalTargets(
  steps: steps,
  sleepMin: sleepMin,
  activeHours: activeHours,
  workoutsPerWeek: workoutsPerWeek,
  activeKcal: activeKcal,
);

/// The services behind one Sleep goal frame.
class SleepGoalFixture {
  SleepGoalFixture._({
    this.openNeed = false,
    this.failed = false,
    this.saving = false,
    this.savedCopy = false,
    this.loadFails = false,
    this.phoneCopy = false,
  });

  /// OpenPencil's wheels: 8 h over a 7 h 30 m need.
  factory SleepGoalFixture.wheels() => SleepGoalFixture._();

  /// OpenPencil's need-from-age view.
  factory SleepGoalFixture.needFromAge() => SleepGoalFixture._(openNeed: true);

  /// OpenPencil's save failure.
  factory SleepGoalFixture.failed() => SleepGoalFixture._(failed: true);

  /// The save in flight, with the wheels still drawn and Save disabled.
  factory SleepGoalFixture.saving() => SleepGoalFixture._(saving: true);

  /// The goals are the saved copy: the phone could not reach the server.
  factory SleepGoalFixture.offline() => SleepGoalFixture._(savedCopy: true);

  /// The profile read answered with the phone profile, which holds no need.
  factory SleepGoalFixture.phoneCopy() => SleepGoalFixture._(phoneCopy: true);

  /// The goals read failed.
  factory SleepGoalFixture.loadFailed() => SleepGoalFixture._(loadFails: true);

  final bool openNeed;
  final bool failed;
  final bool saving;
  final bool savedCopy;
  final bool loadFails;
  final bool phoneCopy;

  final ConnectivityState connectivity = ConnectivityState();

  final MockGoalsService goalsService = MockGoalsService();
  final MockProfileService profile = MockProfileService();

  SleepGoalController put() {
    when(() => profile.showingPhoneCopy).thenReturn(phoneCopy.obs);
    when(() => goalsService.fetch()).thenAnswer((_) async {
      if (loadFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: GoalsService.path,
        );
      }
      return goalFixture();
    });
    if (savedCopy) connectivity.markSavedCopy(DateTime.utc(2026, 11, 30, 5));
    when(() => goalsService.update(any())).thenAnswer((invocation) async {
      final changes =
          invocation.positionalArguments.first as Map<GoalKind, int>;
      return goalTargets(
        steps: changes[GoalKind.steps] ?? 11000,
        sleepMin: changes[GoalKind.sleepMin] ?? 480,
        activeHours: changes[GoalKind.activeHours] ?? 10,
        workoutsPerWeek: changes[GoalKind.workoutsPerWeek] ?? 4,
        activeKcal: changes[GoalKind.activeKcal] ?? 450,
      );
    });
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => profileFixture(
        birthDate: DateTime.utc(1992, 4, 12),
        sleepNeedMin: 450,
        sleepNeedSource: 'age',
        sleepNeedAgeRangeMin: 420,
        sleepNeedAgeRangeMax: 540,
      ),
    );
    final controller = SleepGoalController(
      goals: goalsService,
      profile: profile,
      connectivity: connectivity,
      today: () => goalToday,
    );
    Get.put(controller);
    if (openNeed) controller.openNeedFromAge();
    if (failed) controller.saveFailed.value = true;
    if (saving) controller.saving.value = true;
    return controller;
  }
}
