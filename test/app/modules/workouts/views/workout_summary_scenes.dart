import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/workouts/controllers/workout_summary_controller.dart';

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

/// The run the 00, 08 and 09 frames draw.
ActivityDetail openPencilRun({DateTime? startedAt, int? recoveryHours = 18}) {
  final start = startedAt ?? workoutSummaryIst(12, 11, 7, 10);
  return workoutSummaryDetail(
    startedAt: start,
    durationSec: 2538,
    trainingLoad: 9.6,
    loadUsual: 8.9,
    recoveryHours: recoveryHours,
    intensityLabel: 'Steady',
    loadLabel: 'About usual',
    caloriesEstimated: false,
    weekSessions: 3,
    avgRestLabel: '9 s faster',
    splits: _splits,
    zones: _runZones,
    elevationGainM: 42,
    calories: 412,
    steps: 6120,
    hrDropBpm: 24,
    hrDropLabel: 'Faster drop',
    compareToLast: const ActivityCompare(
      id: 'act_prev',
      distanceM: 6000,
      paceDeltaSec: 9,
      label: '9 s/km slower',
      dayKey: '2026-11-27',
      avgHrDelta: -4,
      liftedKgDelta: 140,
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
  intensityLabel: 'Hard',
  loadLabel: 'About usual',
  weekSessions: 3,
  avgRestLabel: '9 s faster',
  trainingEffect: 2.6,
  trainingEffectLabel: 'Maintains',
  hrDropBpm: 12,
  hrDropLabel: 'About usual',
  compareToLast: const ActivityCompare(
    id: 'act_prev',
    dayKey: '2026-11-26',
    avgHrDelta: -3,
    liftedKgDelta: 140,
  ),
  zones: const [
    ActivityZone(zone: 1, sec: 1200),
    ActivityZone(zone: 2, sec: 1080),
    ActivityZone(zone: 3, sec: 600),
    ActivityZone(zone: 4, sec: 240),
    ActivityZone(zone: 5, sec: 0),
  ],
  splits: null,
  sets: const [
    ActivitySet(n: 1, reps: 8, kg: 60, exercise: 'Squat', restSec: 65),
    ActivitySet(n: 2, reps: 8, kg: 60, exercise: 'Squat', restSec: 72),
    ActivitySet(n: 3, reps: 8, kg: 60, exercise: 'Squat', restSec: 59),
    ActivitySet(n: 4, reps: 8, kg: 45, exercise: 'Bench press', restSec: 68),
    ActivitySet(n: 5, reps: 8, kg: 45, exercise: 'Bench press', restSec: 75),
    ActivitySet(n: 6, reps: 8, kg: 45, exercise: 'Bench press', restSec: 57),
    ActivitySet(n: 7, reps: 10, kg: 40, exercise: 'Row', restSec: 61),
    ActivitySet(n: 8, reps: 10, kg: 40, exercise: 'Row', restSec: 54),
    ActivitySet(n: 9, reps: 10, kg: 40, exercise: 'Row', done: false),
  ],
  steps: 1940,
  avgRestSec: 72,
  vo2Max: null,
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
  intensityLabel: 'Very hard',
  loadLabel: 'Above usual',
  weekSessions: 3,
  trainingEffect: 3.9,
  trainingEffectLabel: 'Builds a lot',
  hrDropBpm: 18,
  hrDropLabel: 'About usual',
  compareToLast: null,
  zones: const [
    ActivityZone(zone: 1, sec: 60),
    ActivityZone(zone: 2, sec: 120),
    ActivityZone(zone: 3, sec: 240),
    ActivityZone(zone: 4, sec: 540),
    ActivityZone(zone: 5, sec: 480),
  ],
  splits: null,
  rounds: const [
    ActivityRound(round: 1, bpm: 158, restDropBpm: 14),
    ActivityRound(round: 2, bpm: 166, restDropBpm: 15),
    ActivityRound(round: 3, bpm: 171, restDropBpm: 14),
    ActivityRound(round: 4, bpm: 175, restDropBpm: 13),
    ActivityRound(round: 5, bpm: 178, restDropBpm: 12),
    ActivityRound(round: 6, bpm: 181, restDropBpm: 11),
    ActivityRound(round: 7, bpm: 179, restDropBpm: 11),
    ActivityRound(round: 8, bpm: 176),
  ],
  workSec: 40,
  restSec: 20,
  avgRestDropBpm: 14,
  vo2Max: null,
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
  trainingEffectLabel: null,
  hrDropBpm: null,
  hrDropLabel: null,
  compareToLast: null,
  vo2Max: null,
  elevationGainM: null,
  steps: null,
  zones: const [],
  splits: null,
  breathRpm: 11,
  mindfulWeek: const ActivityMindfulWeek(done: 3, total: 4),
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
  trainingEffectLabel: null,
  hrDropBpm: null,
  hrDropLabel: null,
  compareToLast: null,
  vo2Max: null,
  splits: const [
    ActivitySplit(km: 1, sec: 440),
    ActivitySplit(km: 2, sec: 432),
    ActivitySplit(km: 3, sec: 425),
    ActivitySplit(km: 4, sec: 418),
    ActivitySplit(km: 5, sec: 412),
    ActivitySplit(km: 6, sec: 406),
  ],
  zones: const [],
  elevationGainM: 42,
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
  trainingEffectLabel: null,
  hrDropBpm: null,
  hrDropLabel: null,
  compareToLast: null,
  vo2Max: null,
  splits: null,
  zones: const [],
  steps: null,
  elevationGainM: null,
);

/// The long recovery run of the 05 frame.
ActivityDetail openPencilRecovery() => workoutSummaryDetail(
  startedAt: workoutSummaryIst(12, 11, 6, 30),
  durationSec: 6240,
  avgHr: 156,
  maxHr: 183,
  minHr: 110,
  calories: 1020,
  trainingLoad: 21.3,
  loadUsual: 8.9,
  recoveryHours: 36,
  loadLabel: 'Above usual',
  trainingEffect: 4.4,
  trainingEffectLabel: 'Builds a lot',
  hrDropBpm: 19,
  hrDropLabel: 'About usual',
  compareToLast: null,
  splits: null,
  zones: const [
    ActivityZone(zone: 1, sec: 480),
    ActivityZone(zone: 2, sec: 900),
    ActivityZone(zone: 3, sec: 2040),
    ActivityZone(zone: 4, sec: 2280),
    ActivityZone(zone: 5, sec: 540),
  ],
  steps: 16000,
);

/// The services and the open sheet behind one OpenPencil frame.
class WorkoutSummaryScene {
  const WorkoutSummaryScene(
    this.harness, {
    this.recoverOpen = false,
    this.sheetOpen = false,
  });

  final WorkoutSummaryHarness harness;
  final bool recoverOpen;
  final bool sheetOpen;

  /// Puts the controller and opens the sheet or the recovery view.
  WorkoutSummaryController put() {
    final controller = harness.controller();
    Get.put(controller);
    if (recoverOpen) controller.openTimeToRecover();
    if (sheetOpen) controller.openLoadInfo();
    return controller;
  }

  static WorkoutSummaryScene run() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilRun(),
      notes: const {
        'workouts.summary.run': _runNote,
        'workouts.summary.offline': _runNote,
      },
    ),
  );

  static WorkoutSummaryScene strength() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilStrength(),
      notes: const {'workouts.summary.strength': 'eight sets done'},
    ),
  );

  static WorkoutSummaryScene hiit() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilHiit(),
      notes: const {'workouts.summary.hiitRounds': 'round 6 hurt'},
    ),
  );

  static WorkoutSummaryScene mind() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilMind(),
      samples: mindSceneSamples(),
      notes: const {'workouts.summary.mind': 'settled well'},
    ),
  );

  static WorkoutSummaryScene noHeartRate() =>
      WorkoutSummaryScene(WorkoutSummaryHarness(detail: openPencilNoHeartRate()));

  static WorkoutSummaryScene manualNoHeartRate() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detail: openPencilManualNoHeartRate()),
  );

  static WorkoutSummaryScene recover() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilRecovery(),
      notes: const {'workouts.summary.timeToRecover': 'a long one'},
    ),
    recoverOpen: true,
  );

  static WorkoutSummaryScene loading() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detailGate: Completer<ActivityDetail>()),
  );

  static WorkoutSummaryScene failed() =>
      WorkoutSummaryScene(WorkoutSummaryHarness(detailFail: true));

  static WorkoutSummaryScene offline() => WorkoutSummaryScene(
    WorkoutSummaryHarness(
      detail: openPencilRun(),
      notes: const {'workouts.summary.offline': _runNote},
      connectivity: ConnectivityState()..offline.value = true,
    ),
  );

  static WorkoutSummaryScene loadInfo() => WorkoutSummaryScene(
    WorkoutSummaryHarness(detail: openPencilRun()),
    sheetOpen: true,
  );

  static WorkoutSummaryScene notSaved() => WorkoutSummaryScene(
    WorkoutSummaryHarness.local(
      notes: const {'workouts.summary.notSaved': _runNote},
    ),
  );
}
