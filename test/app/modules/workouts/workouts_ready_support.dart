import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';

import 'support/ready_fixture.dart';

export 'support/ready_fixture.dart' show registerReadyFallbacks;

/// Builds one OpenPencil state of the Ready screen over mock services.
class ReadyScreenFixture {
  ReadyScreenFixture._({
    required this.sport,
    required this.setup,
    this.activities = const [],
    this.plans = const [],
    this.note,
    this.now,
    this.detailRounds = 0,
    this.live,
    this.battery = 84,
    this.batteryStatus,
    this.activitiesFail = false,
    this.plansFail = false,
    this.saveFail = false,
    this.locationAllowed = true,
    this.activitiesGate,
    this.plansGate,
    this.saveGate,
    this.connectivity,
    this.prepare,
  });

  factory ReadyScreenFixture.distance() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'run',
        startedAt: DateTime.utc(2026, 12, 7, 4, 12),
        durationSec: 2538,
        distanceM: 6900,
        avgHr: 148,
      ),
    ],
    note: 'monday took 42:18',
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.time() => ReadyScreenFixture._(
    sport: const Sport(
      id: 'rowing_machine',
      name: 'Rowing',
      family: SportFamily.indoorCardio,
    ),
    setup: WorkoutSetup.defaultsFor(
      const Sport(
        id: 'rowing_machine',
        name: 'Rowing',
        family: SportFamily.indoorCardio,
      ),
    ).copyWith(goal: DistanceGoal.time, timeSec: 1800, askToEnd: true),
    activities: [
      readyWorkout(
        sportId: 'rowing_machine',
        startedAt: DateTime.utc(2026, 12, 10, 4, 45),
        durationSec: 1690,
        avgHr: 139,
        calories: 310,
      ),
    ],
    note: '28:10 last time',
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.zone() => ReadyScreenFixture._(
    sport: const Sport(
      id: 'outdoor_cycling',
      name: 'Cycling',
      family: SportFamily.distance,
      gps: true,
    ),
    setup:
        WorkoutSetup.defaultsFor(
          const Sport(
            id: 'outdoor_cycling',
            name: 'Cycling',
            family: SportFamily.distance,
            gps: true,
          ),
        ).copyWith(
          goal: DistanceGoal.zone,
          zoneLow: 2,
          zoneHigh: 3,
          outdoor: true,
          askToEnd: true,
        ),
    activities: [
      readyWorkout(
        sportId: 'outdoor_cycling',
        startedAt: DateTime.utc(2026, 12, 5, 3, 20),
        durationSec: 3920,
        distanceM: 24100,
        avgHr: 132,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.intervals() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.intervals,
      intervalReps: 6,
      intervalRepDistanceM: 400,
      intervalRestSec: 90,
    ),
    plans: [
      readyPlan(id: 'pln_tue', name: 'Tue intervals'),
      readyPlan(
        id: 'pln_hill',
        name: 'Hill reps',
        reps: 8,
        repDistanceM: 800,
        restSec: 120,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.strength() => ReadyScreenFixture._(
    sport: sportById('strength')!,
    setup: WorkoutSetup.defaultsFor(sportById('strength')!).copyWith(
      strengthMode: StrengthMode.plan,
      strengthSets: 4,
      strengthRestSec: 90,
      trackSets: true,
      logReps: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'strength',
        startedAt: DateTime.utc(2026, 12, 10, 4, 5),
        durationSec: 2300,
        sets: 4,
        avgHr: 112,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 13, 10),
  );

  factory ReadyScreenFixture.hiitTimed() => ReadyScreenFixture._(
    sport: sportById('hiit')!,
    setup: WorkoutSetup.defaultsFor(sportById('hiit')!).copyWith(
      hiitMode: HiitMode.timed,
      hiitPreset: HiitPreset.tabata,
      hiitRounds: 8,
      hiitWorkSec: 20,
      hiitRestSec: 10,
      warmUp: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'hiit',
        startedAt: DateTime.utc(2026, 12, 8, 4, 5),
        durationSec: 2400,
        maxHr: 171,
        calories: 96,
        id: 'act_hiit',
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
    detailRounds: 8,
  );

  factory ReadyScreenFixture.hiitEveryMinute() => ReadyScreenFixture._(
    sport: sportById('hiit')!,
    setup: WorkoutSetup.defaultsFor(sportById('hiit')!).copyWith(
      hiitMode: HiitMode.everyMinute,
      hiitRounds: 10,
      hiitWorkSec: 60,
      warmUp: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'hiit',
        startedAt: DateTime.utc(2026, 12, 11, 4, 5),
        durationSec: 3600,
        maxHr: 168,
        calories: 121,
        id: 'act_hiit',
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
    detailRounds: 10,
  );

  factory ReadyScreenFixture.game() => ReadyScreenFixture._(
    sport: sportById('football')!,
    setup: WorkoutSetup.defaultsFor(sportById('football')!).copyWith(
      gameMode: GameMode.periods,
      gameSplit: PeriodSplit.halves,
      periodMin: 45,
      breakMin: 15,
    ),
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.indoor() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: false,
      askToEnd: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'run',
        startedAt: DateTime.utc(2026, 12, 7, 4, 12),
        durationSec: 2538,
        distanceM: 6900,
        avgHr: 148,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.noGoal() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(
      sportById('run')!,
    ).copyWith(goal: DistanceGoal.none, outdoor: true, askToEnd: true),
    activities: [
      readyWorkout(
        sportId: 'run',
        startedAt: DateTime.utc(2026, 11, 30, 4, 12),
        durationSec: 2538,
        distanceM: 6900,
        avgHr: 148,
        maxHr: 176,
        calories: 412,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.mind() => ReadyScreenFixture._(
    sport: sportById('yoga')!,
    setup: WorkoutSetup.defaultsFor(sportById('yoga')!).copyWith(
      mindMode: MindBodyMode.time,
      mindTimeSec: 1200,
      quietStrap: true,
    ),
    activities: [
      readyWorkout(
        sportId: 'yoga',
        startedAt: DateTime.utc(2026, 12, 6, 4, 20),
        durationSec: 2700,
        avgHr: 82,
        minHr: 64,
      ),
    ],
    now: DateTime.utc(2026, 12, 11, 14),
  );

  factory ReadyScreenFixture.strapNotConnected() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activities: _runLast(),
    live: const LiveHrState(),
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.loading() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activitiesGate: Completer<List<ActivityMetric>>(),
    plansGate: Completer<List<IntervalPlan>>(),
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.error() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activitiesFail: true,
    plansFail: true,
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.locationOff() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activities: _runLast(),
    locationAllowed: false,
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.offline() {
    final connectivity = ConnectivityState()
      ..markSavedCopy(DateTime.utc(2026, 12, 11, 5));
    return ReadyScreenFixture._(
      sport: sportById('run')!,
      setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
        goal: DistanceGoal.distance,
        distanceM: 5000,
        outdoor: true,
        askToEnd: true,
      ),
      activities: _runLast(),
      connectivity: connectivity,
      now: DateTime.utc(2026, 12, 11, 12, 40),
    );
  }

  factory ReadyScreenFixture.saveSheet() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: _intervalsSetup,
    plans: _intervalPlans,
    now: DateTime.utc(2026, 12, 11, 12, 40),
    prepare: (controller) async => controller.openSavePlan(name: 'Track 400s'),
  );

  factory ReadyScreenFixture.savingIntervals() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: _intervalsSetup,
    plans: _intervalPlans,
    saveGate: Completer<IntervalPlan>(),
    now: DateTime.utc(2026, 12, 11, 12, 40),
    prepare: (controller) async {
      controller.planName.value = 'Track 400s';
      controller.saveStage.value = ReadySaveStage.saving;
    },
  );

  factory ReadyScreenFixture.intervalsSaved() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: _intervalsSetup,
    plans: [
      readyPlan(id: 'pln_saved', name: 'Track 400s'),
      ..._intervalPlans,
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
    prepare: (controller) async {
      controller.saveStage.value = ReadySaveStage.saved;
    },
  );

  factory ReadyScreenFixture.strapBatteryLow() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.distance,
      distanceM: 5000,
      outdoor: true,
      askToEnd: true,
    ),
    activities: _runLast(),
    note: 'monday took 42:18',
    battery: 18,
    batteryStatus: readyBatteryStatus(level: 18),
    now: DateTime.utc(2026, 12, 11, 12, 40),
  );

  factory ReadyScreenFixture.planLimit() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: _intervalsSetup,
    plans: [
      readyPlan(id: 'pln_tue', name: 'Tue intervals'),
      readyPlan(
        id: 'pln_hill',
        name: 'Hill reps',
        reps: 8,
        repDistanceM: 800,
        restSec: 120,
      ),
      for (var index = 0; index < 8; index++)
        readyPlan(id: 'pln_extra_$index', name: 'Plan ${index + 3}'),
    ],
    now: DateTime.utc(2026, 12, 11, 12, 40),
    prepare: (controller) async => controller.openSavePlan(name: 'Track 400s'),
  );

  factory ReadyScreenFixture.saveFailed() => ReadyScreenFixture._(
    sport: sportById('run')!,
    setup: _intervalsSetup,
    plans: _intervalPlans,
    saveFail: true,
    now: DateTime.utc(2026, 12, 11, 12, 40),
    prepare: (controller) async {
      controller.planName.value = 'Track 400s';
      controller.saveStage.value = ReadySaveStage.failed;
    },
  );

  final Sport sport;
  final WorkoutSetup setup;
  final List<ActivityMetric> activities;
  final List<IntervalPlan> plans;
  final String? note;
  final DateTime? now;
  final int detailRounds;
  final LiveHrState? live;
  final int? battery;
  final StrapBatteryStatus? batteryStatus;
  final bool activitiesFail;
  final bool plansFail;
  final bool saveFail;
  final bool locationAllowed;
  final Completer<List<ActivityMetric>>? activitiesGate;
  final Completer<List<IntervalPlan>>? plansGate;
  final Completer<IntervalPlan>? saveGate;
  final ConnectivityState? connectivity;
  final Future<void> Function(ReadyController)? prepare;
  ReadyHarness? harness;

  ReadyController put() {
    final harness = ReadyHarness(
      storedSetup: setup,
      activities: activities,
      plans: plans,
      detailRounds: detailRounds,
      live: live,
      battery: battery,
      batteryStatus: batteryStatus,
      activitiesFail: activitiesFail,
      plansFail: plansFail,
      saveFail: saveFail,
      locationAllowed: locationAllowed,
      activitiesGate: activitiesGate,
      plansGate: plansGate,
      saveGate: saveGate,
      connectivity: connectivity,
      notes: {
        if (note != null) 'workouts.ready.00-distance-goal': note!,
        if (note != null) 'workouts.ready.01-time-goal': note!,
      },
    );
    this.harness = harness;
    final controller = harness.controller(sport: sport, now: now);
    controller.setup.value = setup;
    Get.put(controller);
    final run = prepare;
    if (run != null) unawaited(run(controller));
    return controller;
  }
}

List<ActivityMetric> _runLast() => [
  readyWorkout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 12, 7, 4, 12),
    durationSec: 2538,
    distanceM: 6900,
    avgHr: 148,
  ),
];

WorkoutSetup get _intervalsSetup =>
    WorkoutSetup.defaultsFor(sportById('run')!).copyWith(
      goal: DistanceGoal.intervals,
      intervalReps: 6,
      intervalRepDistanceM: 400,
      intervalRestSec: 90,
    );

List<IntervalPlan> get _intervalPlans => [
  readyPlan(id: 'pln_tue', name: 'Tue intervals'),
  readyPlan(
    id: 'pln_hill',
    name: 'Hill reps',
    reps: 8,
    repDistanceM: 800,
    restSec: 120,
  ),
];
