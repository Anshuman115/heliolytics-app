// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_moments.dart';

import '../../../core/support/screen_harness.dart';
import '../today_test_support.dart';

class MockCheckIns extends Mock implements CheckInsService {}

class MockPending extends Mock implements CheckInPendingStorage {}

/// The moments page at [now], with the cards the moment needs.
TodayFixture _fixture({
  required DateTime now,
  int readiness = 78,
  Verdict verdict = Verdict.push,
  int steps = 9210,
  int energyNow = 54,
  int recharged = 41,
  int drained = 26,
  bool recovered = false,
  DateTime? readyAt,
  int? hoursLeft,
  double load = 12.4,
  int hr = 56,
  List<ActivityMetric>? activities,
  List<ReadinessBand>? bands,
}) {
  return TodayFixture()
    ..now = now
    ..metric = ((key) {
      final offset =
          DateTime.parse(todayKey).difference(DateTime.parse(key)).inDays;
      final pattern = bands ?? _dotBands;
      final index = pattern.length - 1 - offset;
      return dayMetric(
        key,
        readiness: readiness,
        verdict: verdict,
        steps: steps,
        trainingLoad: load,
        band: index >= 0 && index < pattern.length
            ? pattern[index]
            : ReadinessBand.good,
      );
    })
    ..stepsDay = StepsDay(
      dayKey: todayKey,
      goal: 10000,
      hourly: _hourly(now, steps),
      asOfAt: now,
    )
    ..energy = EnergyDay(
      dayKey: todayKey,
      now: energyNow,
      recharged: recharged,
      drained: drained,
      rechargeSplit: const EnergyRechargeSplit(sleep: 31, calmRest: 10),
      drainSplit: const EnergyDrainSplit(movement: 18, stress: 3, awake: 1),
      workoutProjection: const EnergyWorkoutProjection(
        sportId: 'run',
        steps: 5000,
        workoutsCounted: 12,
      ),
      waking30: [
        for (var index = 0; index < 10; index++)
          EnergyWakingDay(
            dayKey: '2026-11-2$index',
            value: 58 + index % 6,
            classification: index < 6
                ? EnergyWakingBand.full
                : index < 7
                ? EnergyWakingBand.some
                : null,
          ),
      ],
    )
    ..recovery = RecoveryTime(
      dayKey: todayKey,
      hoursLeft: hoursLeft ?? 18,
      recovered: recovered,
      readyAt: readyAt,
    )
    ..heartRate = MetricDaySummary(
      dayKey: todayKey,
      value: hr.toDouble(),
      average: 62,
      points: 1200,
      latestAt: istAt(13, 10),
      chart: const [
        TrendChartPoint(x: 0, value: 56),
        TrendChartPoint(x: 1, value: 56),
        TrendChartPoint(x: 2, value: 56),
        TrendChartPoint(x: 3, value: 57),
        TrendChartPoint(x: 4, value: 57),
        TrendChartPoint(x: 5, value: 56),
        TrendChartPoint(x: 6, value: 56),
        TrendChartPoint(x: 7, value: 56),
        TrendChartPoint(x: 8, value: 55),
        TrendChartPoint(x: 9, value: 56),
        TrendChartPoint(x: 10, value: 56),
        TrendChartPoint(x: 11, value: 56),
        TrendChartPoint(x: 12, value: 57),
        TrendChartPoint(x: 13, value: 56),
        TrendChartPoint(x: 14, value: 56),
        TrendChartPoint(x: 15, value: 56),
        TrendChartPoint(x: 16, value: 56),
        TrendChartPoint(x: 17, value: 56),
      ],
    )
    ..activities = activities ?? _dayActivities()
    ..recent = [
      for (var index = 0; index < 12; index++)
        ActivityMetric(
          kind: ActivityKind.workout,
          dayKey: dayKeyFor(istAt(17, 45, day: 30 - index * 2)),
          startedAt: istAt(17, 45, day: 30 - index * 2),
          endedAt: istAt(18, 30, day: 30 - index * 2),
          durationSec: 2700,
          sportType: 2,
          sportName: 'Run',
          hasDetail: true,
          distanceM: 6100,
        ),
    ]
    ..notes = const DayNotes(
      dayKey: todayKey,
      notes: {
        'today.moments.waking': 'good morning',
        'today.moments.midday': 'plenty left',
        'today.moments.workout': 'good time for it',
        'today.moments.after': 'settling',
        'today.moments.evening': 'full day',
        'today.moments.night': 'lights out soon',
        'today.check-in': 'good morning',
      },
    );
}

/// The workout frame's last ten days: seven at goal, then three lighter.
const List<ReadinessBand> _workoutBands = [
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.low,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
];

const List<ReadinessBand> _dotBands = [
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.low,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
];

/// The pen day's walks and runs, with the names the frames write.
List<ActivityMetric> _dayActivities() => [
  ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(7, 10),
    endedAt: istAt(7, 52),
    durationSec: 2520,
    sportType: 2,
    sportName: 'Run',
    hasDetail: true,
    distanceM: 6100,
    maxHr: 162,
  ),
  ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(18, 5),
    endedAt: istAt(18, 40),
    durationSec: 2100,
    sportType: 1,
    sportName: 'Walk',
    hasDetail: true,
    distanceM: 1200,
    maxHr: 128,
  ),
];

/// The After frame's day: the run is the newest workout, ending 18:38.
List<ActivityMetric> _afterActivities() => [
  ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(7, 5),
    endedAt: istAt(7, 40),
    durationSec: 2100,
    sportType: 1,
    sportName: 'Walk',
    hasDetail: true,
    distanceM: 1200,
    maxHr: 128,
  ),
  ActivityMetric(
    id: 'run-1',
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(17, 56),
    endedAt: istAt(18, 38),
    durationSec: 2538,
    sportType: 2,
    sportName: 'Run',
    hasDetail: true,
    distanceM: 6100,
    maxHr: 162,
  ),
];

/// The studio's running recording at the During frame's clock.
WorkoutRecording _liveRecording(DateTime now) => WorkoutRecording(
  session: WorkoutSession(
    sportId: 'run',
    state: WorkoutSessionState.recording,
    startedAt: now.subtract(const Duration(seconds: 1456)),
    elapsedSec: 1456,
    distanceM: 3900,
    steps: 3020,
  ),
  gpsAccuracyM: 8,
  findingGps: false,
  autoPauseAfter: const Duration(minutes: 5),
  stillSince: now,
  estimateDistanceM: 3020,
  estimatePaceSecPerKm: 482,
  avgPaceSecPerKm: 373,
  avgBpm: 142,
  kcal: 236,
);

/// A day of steps that peaks in the morning and climbs again after lunch.
List<int> _hourly(DateTime now, int total) {
  final hour = istWallClock(now).hour;
  return [
    for (var index = 0; index < 24; index++)
      if (index <= hour && index >= 6)
        600 + (index % 4) * 450
      else if (index > hour && index <= 19)
        0
      else
        0,
  ];
}

Widget _moments(TodayFixture fixture, {void Function(TodayController)? setup}) {
  final controller = Get.put(fixture.put());
  setup?.call(controller);
  addTearDown(() => Get.delete<TodayController>(force: true));
  return const TodayMomentsView();
}

Widget _wakingWithCheckIn(
  TodayFixture fixture,
  CheckInController checkIn,
) {
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  return TodayMomentsView(
    forceMoment: TodayMoment.waking,
    checkIn: checkIn,
  );
}

CheckInController _checkIn({
  required DateTime now,
  CheckIn? answer,
  bool offline = false,
  Future<void> Function()? save,
  CheckInPendingStorage? pendingOverride,
}) {
  final service = MockCheckIns();
  final pending = pendingOverride ?? MockPending();
  if (pendingOverride == null) {
    when(() => pending.read()).thenAnswer((_) async => null);
    when(() => pending.save(any(), any())).thenAnswer((_) async {});
    when(() => pending.clear()).thenAnswer((_) async {});
  }
  when(() => service.fetchDay(any())).thenAnswer(
    (_) async => answer ?? const CheckIn(dayKey: todayKey),
  );
  when(() => service.save(any(), any())).thenAnswer((_) async {
    if (save != null) await save();
  });
  final connectivity = ConnectivityState();
  connectivity.offline.value = offline;
  final controller = CheckInController(
    service: service,
    connectivity: connectivity,
    pending: pending,
    now: () => now,
  );
  Get.put(controller);
  addTearDown(() => Get.delete<CheckInController>(force: true));
  return controller;
}

TodayFixture debugWakingFixture() => _fixture(now: istAt(6, 52), recovered: true);
CheckInController debugCheckIn(DateTime now) => _checkIn(now: now);

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });

  screenCaptureTests('today/moments', {
    '00-waking': () => _wakingWithCheckIn(
      _fixture(now: istAt(6, 52), steps: 240),
      _checkIn(now: istAt(6, 52)),
    ),
    '01-midday': () => _moments(
      _fixture(
        now: istAt(12, 40),
        steps: 6120,
        energyNow: 64,
        drained: 22,
        recovered: true,
      ),
    ),
    '02-workout': () => _moments(
      _fixture(
        now: istAt(17, 30),
        steps: 6120,
        energyNow: 64,
        drained: 22,
        recovered: true,
        load: 4.1,
        bands: _workoutBands,
      ),
    ),
    '03-during': () => _moments(
      _fixture(now: istAt(17, 10), steps: 9140, recovered: true)
        ..liveRecording = _liveRecording(istAt(17, 10)),
    ),
    '04-after': () {
      final fixture = _fixture(
        now: istAt(18, 40),
        steps: 11240,
        energyNow: 41,
        drained: 18,
        readyAt: istAt(21, 0),
        hoursLeft: 3,
        hr: 104,
        activities: _afterActivities(),
      )
        ..detail = ActivityDetail(
          kind: ActivityKind.workout,
          dayKey: todayKey,
          startedAt: istAt(17, 56),
          endedAt: istAt(18, 38),
          durationSec: 2538,
          sportType: 2,
          sportName: 'Run',
          hasDetail: true,
          zones: const [
            ActivityZone(zone: 2, sec: 300),
            ActivityZone(zone: 3, sec: 1900),
            ActivityZone(zone: 4, sec: 300),
          ],
        );
      return _moments(fixture);
    },
    '05-evening': () => _moments(
      _fixture(
        now: istAt(19, 40),
        steps: 11240,
        energyNow: 38,
        recharged: 41,
        drained: 26,
        hr: 71,
      ),
    ),
    '06-night': () => _moments(
      _fixture(
        now: istAt(22, 40),
        steps: 11240,
        energyNow: 31,
        recharged: 41,
        drained: 26,
        hr: 61,
      ),
    ),
  });

  screenCaptureTests('today/check-in', {
    '00-how-do-you-feel': () => _wakingWithCheckIn(
      _fixture(now: istAt(6, 42), steps: 240),
      _checkIn(now: istAt(6, 52)),
    ),
    '01-answered': () => _wakingWithCheckIn(
      _fixture(now: istAt(6, 55), steps: 240),
      _checkIn(
        now: istAt(6, 55),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      ),
    ),
    '02-edit-answer': () {
      final checkIn = _checkIn(
        now: istAt(7, 10),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      )..beginEdit();
      return _wakingWithCheckIn(_fixture(now: istAt(7, 10), steps: 240), checkIn);
    },
    '03-done-and-dimmed': () => _wakingWithCheckIn(
      _fixture(now: istAt(8, 30), steps: 240),
      _checkIn(
        now: istAt(8, 30),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      ),
    ),
    '04-save-failed': () {
      final checkIn = _checkIn(
        now: istAt(6, 56),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
        save: () => Future<void>.error(
          StateError('offline save failed'),
        ),
      )..answer(4);
      return _wakingWithCheckIn(_fixture(now: istAt(6, 56), steps: 240), checkIn);
    },
    '05-saving': () {
      final checkIn = _checkIn(
        now: istAt(6, 55),
        save: () => Completer<void>().future,
      )..answer(4);
      return _wakingWithCheckIn(_fixture(now: istAt(6, 55), steps: 240), checkIn);
    },
    '06-offline-queued': () {
      final checkIn = _checkIn(now: istAt(6, 55), offline: true)..answer(4);
      return _wakingWithCheckIn(_fixture(now: istAt(6, 55), steps: 240), checkIn);
    },
  });
}
