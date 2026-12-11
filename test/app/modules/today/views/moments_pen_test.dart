// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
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

TodayFixture debugWakingFixture() => penMomentsFixture(now: istAt(6, 52), recovered: true);
CheckInController debugCheckIn(DateTime now) => _checkIn(now: now);

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });

  screenCaptureTests('today/moments', {
    '00-waking': () => _wakingWithCheckIn(
      penMomentsFixture(now: istAt(6, 52), steps: 240),
      _checkIn(now: istAt(6, 52)),
    ),
    '01-midday': () => _moments(
      penMomentsFixture(
        now: istAt(12, 40),
        steps: 6120,
        energyNow: 64,
        drained: 22,
        recovered: true,
      ),
    ),
    '02-workout': () => _moments(
      penMomentsFixture(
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
      penMomentsFixture(now: istAt(17, 10), steps: 9140, recovered: true)
        ..liveRecording = _liveRecording(istAt(17, 10)),
    ),
    '04-after': () {
      final fixture = penMomentsFixture(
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
      penMomentsFixture(
        now: istAt(19, 40),
        steps: 11240,
        energyNow: 38,
        recharged: 41,
        drained: 26,
        hr: 71,
      ),
    ),
    '06-night': () => _moments(
      penMomentsFixture(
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
      penMomentsFixture(now: istAt(6, 42), steps: 240),
      _checkIn(now: istAt(6, 52)),
    ),
    '01-answered': () => _wakingWithCheckIn(
      penMomentsFixture(now: istAt(6, 55), steps: 240),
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
      return _wakingWithCheckIn(penMomentsFixture(now: istAt(7, 10), steps: 240), checkIn);
    },
    '03-done-and-dimmed': () => _wakingWithCheckIn(
      penMomentsFixture(now: istAt(8, 30), steps: 240),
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
      return _wakingWithCheckIn(penMomentsFixture(now: istAt(6, 56), steps: 240), checkIn);
    },
    '05-saving': () {
      final checkIn = _checkIn(
        now: istAt(6, 55),
        save: () => Completer<void>().future,
      )..answer(4);
      return _wakingWithCheckIn(penMomentsFixture(now: istAt(6, 55), steps: 240), checkIn);
    },
    '06-offline-queued': () {
      final checkIn = _checkIn(now: istAt(6, 55), offline: true)..answer(4);
      return _wakingWithCheckIn(penMomentsFixture(now: istAt(6, 55), steps: 240), checkIn);
    },
  });
}
