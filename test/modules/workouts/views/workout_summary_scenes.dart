import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';

import '../support/workout_summary_fixture.dart';

/// IST wall clock on a 2026 day as a UTC instant.
DateTime workoutSummaryIst(int month, int day, int hour, int minute) =>
    DateTime.utc(
      2026,
      month,
      day,
      hour,
      minute,
    ).subtract(const Duration(hours: 5, minutes: 30));

const List<ActivityZone> _runZones = [
  ActivityZone(zone: 1, sec: 180),
  ActivityZone(zone: 2, sec: 540),
  ActivityZone(zone: 3, sec: 960),
  ActivityZone(zone: 4, sec: 600),
  ActivityZone(zone: 5, sec: 180),
];

const List<ActivitySplit> _splits = [
  ActivitySplit(km: 1, sec: 440, zone: 3),
  ActivitySplit(km: 2, sec: 432, zone: 3),
  ActivitySplit(km: 3, sec: 425, zone: 3),
  ActivitySplit(km: 4, sec: 418, zone: 4),
  ActivitySplit(km: 5, sec: 412, zone: 4),
  ActivitySplit(km: 6, sec: 406, zone: 5),
];

const String _runNote = 'negative split';
const String _noteSlot = 'workouts.summary.$workoutSummaryId';

/// The run the 00, 08 and 09 frames draw.
ActivityDetail openPencilRun({DateTime? startedAt, int? recoveryHours = 18}) {
  final start = startedAt ?? workoutSummaryIst(12, 11, 7, 10);
  return workoutSummaryDetail(
    startedAt: start,
    durationSec: 2538,
    trainingLoad: 9.6,
    loadUsual: 8.9,
    recoveryHours: recoveryHours,
    caloriesEstimated: false,
    splits: _splits,
    zones: _runZones,
    calories: 412,
    steps: 6120,
    hrDropBpm: 24,
    compareToLast: const ActivityCompare(
      id: 'act_prev',
      distanceM: 6000,
      paceDeltaSec: 9,
      dayKey: '2026-11-27',
      avgHrDelta: -4,
    ),
  );
}

/// The strength session of the 01 frame.
ActivityDetail openPencilStrength() => workoutSummaryDetail(
  startedAt: workoutSummaryIst(11, 29, 17, 30),
  durationSec: 3124,
  sportType: 52,
  sportName: 'Strength',
  avgHr: 121,
  maxHr: 158,
  minHr: 92,
  distanceM: null,
  calories: 286,
  trainingLoad: 7.9,
  loadUsual: 8.9,
  recoveryHours: 12,
  trainingEffect: 2.6,
  hrDropBpm: 12,
  compareToLast: const ActivityCompare(
    id: 'act_prev',
    dayKey: '2026-11-26',
    avgHrDelta: -3,
  ),
  zones: const [
    ActivityZone(zone: 1, sec: 1200),
    ActivityZone(zone: 2, sec: 1080),
    ActivityZone(zone: 3, sec: 600),
    ActivityZone(zone: 4, sec: 240),
    ActivityZone(zone: 5, sec: 0),
  ],
  splits: null,
  steps: 1940,
);

/// The HIIT session of the 02 frame.
ActivityDetail openPencilHiit() => workoutSummaryDetail(
  startedAt: workoutSummaryIst(12, 11, 12, 10),
  durationSec: 1440,
  sportType: 49,
  sportName: 'HIIT',
  avgHr: 163,
  maxHr: 181,
  minHr: 120,
  distanceM: null,
  calories: 318,
  trainingLoad: 14.8,
  loadUsual: 8.9,
  recoveryHours: 30,
  trainingEffect: 3.9,
  hrDropBpm: 18,
  compareToLast: null,
  zones: const [
    ActivityZone(zone: 1, sec: 60),
    ActivityZone(zone: 2, sec: 120),
    ActivityZone(zone: 3, sec: 240),
    ActivityZone(zone: 4, sec: 540),
    ActivityZone(zone: 5, sec: 480),
  ],
  splits: null,
);

/// The mind session of the 03 frame.
ActivityDetail openPencilMind() => workoutSummaryDetail(
  startedAt: workoutSummaryIst(11, 28, 21, 30),
  durationSec: 900,
  sportType: 60,
  sportName: 'Meditation',
  avgHr: 68,
  maxHr: 78,
  minHr: 59,
  distanceM: null,
  calories: 21,
  trainingLoad: null,
  loadUsual: null,
  recoveryHours: null,
  trainingEffect: null,
  hrDropBpm: null,
  compareToLast: null,
  steps: null,
  zones: const [],
  splits: null,
);

/// Three readings inside the mind session: start, lowest and end.
List<HeartRateSample> mindSceneSamples() {
  final start = workoutSummaryIst(11, 28, 21, 30);
  return [
    HeartRateSample(dayKey: workoutSummaryDayKey, sampledAt: start, bpm: 78),
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.add(const Duration(minutes: 7)),
      bpm: 59,
    ),
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.add(const Duration(minutes: 15)),
      bpm: 62,
    ),
  ];
}

/// The no-heart-rate run of the 04 frame.
ActivityDetail openPencilNoHeartRate() => workoutSummaryDetail(
  id: 'w1733000000',
  startedAt: workoutSummaryIst(11, 28, 7, 40),
  durationSec: 2538,
  avgHr: null,
  maxHr: null,
  minHr: null,
  calories: 380,
  caloriesEstimated: true,
  trainingLoad: null,
  loadUsual: null,
  recoveryHours: null,
  trainingEffect: null,
  hrDropBpm: null,
  compareToLast: null,
  splits: const [
    ActivitySplit(km: 1, sec: 440),
    ActivitySplit(km: 2, sec: 432),
    ActivitySplit(km: 3, sec: 425),
    ActivitySplit(km: 4, sec: 418),
    ActivitySplit(km: 5, sec: 412),
    ActivitySplit(km: 6, sec: 406),
  ],
  zones: const [],
  steps: 6120,
);

/// The manual strength entry of frame 11: a server summary with no trace and
/// no heart rate.
ActivityDetail openPencilManualNoHeartRate() => workoutSummaryDetail(
  id: 'man_0123456789abcdef',
  startedAt: workoutSummaryIst(11, 29, 17, 30),
  durationSec: 3124,
  sportType: 52,
  sportName: 'Strength',
  avgHr: null,
  maxHr: null,
  minHr: null,
  distanceM: null,
  calories: null,
  trainingLoad: null,
  loadUsual: null,
  recoveryHours: null,
  trainingEffect: null,
  hrDropBpm: null,
  compareToLast: null,
  splits: null,
  zones: const [],
  steps: null,
);

/// The services and the open sheet behind one OpenPencil frame.
class WorkoutSummaryScene {
  const WorkoutSummaryScene(
    this.harness, {
    this.sheetOpen = false,
  });

  final WorkoutSummaryHarness harness;
  final bool sheetOpen;

  /// Puts the controller and opens the sheet.
  WorkoutSummaryController put() {
    final controller = harness.controller();
    Get.put(controller);
    if (sheetOpen) controller.openLoadInfo();
    return controller;
  }

  static WorkoutSummaryScene run() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilRun(),
      notes: const {_noteSlot: _runNote},
    ),
  );

  static WorkoutSummaryScene strength() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilStrength(),
      notes: const {_noteSlot: 'felt strong'},
    ),
  );

  static WorkoutSummaryScene hiit() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilHiit(),
      notes: const {_noteSlot: 'hard finish'},
    ),
  );

  static WorkoutSummaryScene mind() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilMind(),
      samples: mindSceneSamples(),
      notes: const {_noteSlot: 'settled well'},
    ),
  );

  static WorkoutSummaryScene noHeartRate() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilNoHeartRate(),
      syncedAt: openPencilNoHeartRate().startedAt,
    ),
  );

  static WorkoutSummaryScene manualNoHeartRate() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detail: openPencilManualNoHeartRate()),
  );

  static WorkoutSummaryScene loading() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detailGate: Completer<ActivityDetail>()),
  );

  static WorkoutSummaryScene failed() =>
      WorkoutSummaryScene(WorkoutSummaryHarness(detailFail: true));

  static WorkoutSummaryScene offline() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilRun(),
      notes: const {_noteSlot: _runNote},
      connectivity: ConnectivityState()..offline.value = true,
    ),
  );

  static WorkoutSummaryScene loadInfo() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detail: openPencilRun()),
    sheetOpen: true,
  );

  static WorkoutSummaryScene notSaved() => WorkoutSummaryScene(
    WorkoutSummaryHarness.local(),
  );
}
