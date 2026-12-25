import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';

import 'support/ready_fixture.dart';

export 'support/ready_fixture.dart' show registerReadyFallbacks;

/// Builds one state of the Ready screen over mock services.
class ReadyScreenFixture {
  ReadyScreenFixture._(this.sportId, this.harness);

  /// The badminton frame OpenPencil draws.
  factory ReadyScreenFixture.free() => ReadyScreenFixture._(
    'badminton',
    ReadyHarness(
      activities: [
        readyWorkout(
          sportId: 'badminton',
          startedAt: DateTime.utc(2026, 11, 30, 4, 12),
          durationSec: 2538,
          avgHr: 148,
          maxHr: 176,
        ),
      ],
    ),
  );

  factory ReadyScreenFixture.run({WorkoutSetup? setup}) => ReadyScreenFixture._(
    'run',
    ReadyHarness(activities: _runLast(), storedSetup: setup),
  );

  factory ReadyScreenFixture.strapNotConnected() => ReadyScreenFixture._(
    'run',
    ReadyHarness(activities: _runLast(), live: const LiveHrState()),
  );

  factory ReadyScreenFixture.loading() => ReadyScreenFixture._(
    'run',
    ReadyHarness(activitiesGate: Completer<List<ActivityMetric>>()),
  );

  factory ReadyScreenFixture.error() =>
      ReadyScreenFixture._('run', ReadyHarness(activitiesFail: true));

  factory ReadyScreenFixture.locationOff() => ReadyScreenFixture._(
    'run',
    ReadyHarness(activities: _runLast(), locationAllowed: false),
  );

  factory ReadyScreenFixture.offline() => ReadyScreenFixture._(
    'run',
    ReadyHarness(
      activities: _runLast(),
      connectivity: ConnectivityState()
        ..markSavedCopy(DateTime.utc(2026, 12, 11, 5)),
    ),
  );

  factory ReadyScreenFixture.strapBatteryLow() => ReadyScreenFixture._(
    'run',
    ReadyHarness(
      activities: _runLast(),
      battery: 18,
      batteryStatus: readyBatteryStatus(level: 18),
    ),
  );

  final String sportId;
  final ReadyHarness harness;

  ReadyController put() => Get.put(
    harness.controller(
      sport: sportById(sportId),
      now: DateTime.utc(2026, 12, 11, 12, 40),
    ),
  );
}

List<ActivityMetric> _runLast() => [
  readyWorkout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 12, 7, 4, 12),
    durationSec: 2538,
    distanceM: 6900,
    avgHr: 148,
    maxHr: 176,
    calories: 412,
  ),
];
