import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';

import 'support/ready_fixture.dart';

export 'support/ready_fixture.dart' show registerReadyFallbacks;

/// Builds one Pen state of the Ready screen over mock services.
class ReadyScreenFixture {
  ReadyScreenFixture._({
    required this.sport,
    required this.setup,
    this.activities = const [],
    this.plans = const [],
    this.note,
    this.now,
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

  final Sport sport;
  final WorkoutSetup setup;
  final List<ActivityMetric> activities;
  final List<IntervalPlan> plans;
  final String? note;
  final DateTime? now;

  ReadyController put() {
    final harness = ReadyHarness(
      storedSetup: setup,
      activities: activities,
      plans: plans,
      notes: {
        if (note != null) 'workouts.ready.00-distance-goal': note!,
        if (note != null) 'workouts.ready.01-time-goal': note!,
      },
    );
    final controller = harness.controller(sport: sport, now: now);
    Get.put(controller);
    return controller;
  }
}
