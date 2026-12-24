// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/nudges.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';

import '../../../core/support/screen_harness.dart';
import '../../live_glance/live_glance_test_support.dart';
import '../today_test_support.dart';

class MockNudges extends Mock implements NudgesService {}

class MockCheckIns extends Mock implements CheckInsService {}

class MockPending extends Mock implements CheckInPendingStorage {}

Widget _screen(TodayFixture fixture) {
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  return const TodayView();
}

/// The page with a check-in card and, when [alerts] has rows, the strap alert
/// row over them.
Widget _conditional(
  TodayFixture fixture, {
  CheckIn? answer,
  List<Nudge> alerts = const [],
  Future<CheckIn> Function()? fetch,
  Future<void> Function()? save,
  ConnectivityState? connectivity,
  void Function(CheckInController)? prepare,
}) {
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  final now = fixture.now ?? fixedNow();
  final checkIns = MockCheckIns();
  final pending = MockPending();
  final stored = <String, int>{};
  when(() => pending.read()).thenAnswer((_) async => Map.of(stored));
  when(() => pending.save(any(), any())).thenAnswer((invocation) async {
    stored[invocation.positionalArguments[0] as String] =
        invocation.positionalArguments[1] as int;
  });
  when(() => pending.clear(any())).thenAnswer((invocation) async {
    stored.remove(invocation.positionalArguments[0] as String);
  });
  when(() => checkIns.fetchDay(any())).thenAnswer(
    (_) async =>
        fetch == null ? answer ?? const CheckIn(dayKey: todayKey) : fetch(),
  );
  when(() => checkIns.save(any(), any())).thenAnswer((_) async {
    if (save != null) await save();
  });
  final controller = CheckInController(
    service: checkIns,
    connectivity: connectivity ?? fixture.connectivity,
    pending: pending,
    now: () => now,
  );
  Get.put<CheckInController>(controller);
  if (prepare != null) prepare(controller);
  addTearDown(() => Get.delete<CheckInController>(force: true));
  if (alerts.isNotEmpty) {
    final nudges = MockNudges();
    when(
      () => nudges.fetchHealthDay(any(), allowFixture: false),
    ).thenAnswer((_) async => Nudges(items: alerts));
    Get.put<StrapAlertController>(
      StrapAlertController(
        nudges: nudges,
        notes: fixture.controller.dayNotes,
        selectedDay: fixture.controller.selectedDayKey,
      ),
    );
    addTearDown(() => Get.delete<StrapAlertController>(force: true));
  }
  return const TodayView();
}

/// The good morning page with one gesture on screen: a header swipe, a pull,
/// a running sync or a stopped one.
Widget _gesture({
  double swipe = 0,
  double pull = 0,
  SyncRunSnapshot? run,
  BandFailure? failure,
}) {
  final fixture = openPencilGoodMorning();
  if (run != null) fixture.syncRun = Rx(run);
  if (failure != null) {
    fixture.bandState = Rx(BandSessionSnapshot(failure: failure));
  }
  final controller = fixture.put();
  Get.put(controller);
  addTearDown(() => Get.delete<TodayController>(force: true));
  if (swipe != 0) controller.headerSwipe.value = swipe;
  if (pull != 0) controller.addSyncPull(pull);
  return const TodayView();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  screenCaptureTests('today/today', {
    '00-good-morning': () => _screen(openPencilGoodMorning()),
    '01-off-morning': () => _screen(openPencilOffMorning()),
    '02-moderate': () => _screen(openPencilModerate()),
    '03-loading': () => _screen(TodayFixture()..pending = true),
    '04-failed-to-load': () => _screen(openPencilFailedToLoad()),
    '06-no-data-for-day': () => _screen(openPencilNoData()),
    '07-baseline-learning': () => _screen(openPencilBaselineLearning()),
    '08-no-readiness-score': () => _screen(openPencilNoReadiness()),
    '09-no-sleep-session': () => _screen(openPencilNoSleep()),
    '10-no-activities': () => _screen(openPencilNoActivities()),
    '11-partial-signals': () => _screen(openPencilPartialSignals()),
    '12-stale': () => _screen(openPencilStale()),
    '13-past-day-selected': () => _screen(openPencilPastDay()),
    '14-calendar-sheet': () => _screen(openPencilCalendarSheet()),
    '15-bluetooth-off': () => _screen(openPencilBluetoothOff()),
    '16-body-section-loading': () => _screen(openPencilBodyLoading()),
    '17-body-section-error': () => _screen(openPencilBodyError()),
    '18-morning-check-in': () =>
        _conditional(openPencilGoodMorning()..now = istAt(6, 52)),
    '19-strap-alert-checked-in': () => _conditional(
      openPencilGoodMorning()..now = istAt(11, 50),
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      alerts: [
        Nudge(
          id: 'ndg_hr',
          type: 'highHeartRate',
          at: istAt(11, 42),
          value: 128,
          unit: 'bpm',
          atRest: true,
        ),
        Nudge(
          id: 'ndg_stress',
          type: 'highStress',
          at: istAt(11, 20),
          value: 82,
        ),
      ],
    ),
    // A distance run started at 07:10, now 07:34:36: 4.3 km of an 8 km goal
    // at 5:42 /km, 152 bpm now and 148 average, 238 kcal, and a day with no
    // activities.
    '20-live-workout': () {
      final clock = GlanceClock(istAt(7, 34, second: 36));
      final fixture = openPencilNoActivities()..now = clock.now;
      fixture.liveGlance = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(
          clock: clock,
          elapsedSec: 1476,
          distanceM: 4300,
          paceSecPerKm: 342,
          avgBpm: 148,
          kcal: 238,
        ),
      );
      addTearDown(fixture.liveGlance!.dispose);
      return _screen(fixture);
    },
    // The good morning page drawn tall enough to show the row after the cards.
    '22-all-metrics-entry': () => _screen(openPencilGoodMorning()),
    // A failed sync keeps the populated day under its banner.
    '24-sync-failed-kept-day': () => _screen(openPencilSyncFailedKeptDay()),
    // The approved roomier supporting cards (Sleep, Load, Body, Stress, Day).
    '25-roomier-cards': () => _screen(openPencilGoodMorning()),
    // The phone's radio is off: the header chip reads Bluetooth off.
    '26-bluetooth-off-chip': () =>
        _screen(openPencilGoodMorning()..bluetooth = BandRadioState.off),
    '27-start-pill': () => _screen(openPencilGoodMorning()),
    '28-start-pill-bluetooth-off': () =>
        _screen(openPencilGoodMorning()..bluetooth = BandRadioState.off),
  });
  screenCaptureTests('today/check-in', {
    '00-how-do-you-feel': () =>
        _conditional(openPencilGoodMorning(readiness: 78)..now = istAt(6, 52)),
    '04-save-failed': () => _conditional(
      openPencilGoodMorning(readiness: 78)..now = istAt(6, 56),
      save: () => Future<void>.error(StateError('save failed')),
      prepare: (checkIn) => checkIn.answer(4),
    ),
    '05-saving': () {
      final gate = Completer<void>();
      return _conditional(
        openPencilGoodMorning(readiness: 78)..now = istAt(6, 55),
        save: () => gate.future,
        prepare: (checkIn) => checkIn.answer(4),
      );
    },
    '06-offline-queued': () => _conditional(
      openPencilGoodMorning(readiness: 78)..now = istAt(6, 55),
      connectivity: ConnectivityState(
        check: () async => const [ConnectivityResult.none],
      ),
      prepare: (checkIn) => checkIn.answer(4),
    ),
    '07-load-failed': () => _conditional(
      openPencilGoodMorning(readiness: 78)..now = istAt(6, 52),
      fetch: () async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/check-ins',
      ),
    ),
    '08-one-tap': () => _conditional(
      openPencilGoodMorning(readiness: 78)..now = istAt(6, 55),
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
    ),
  });
  // OpenPencil draws every gesture frame on a good day, though the sync failed
  // export's theme metadata says off: the frame itself uses the on palette.
  screenCaptureTests('today/gestures', dayState: TdDayState.on, {
    '00-swipe-header': () => _gesture(swipe: 60),
    '01-pull-to-sync': () => _gesture(pull: TodayController.pullSyncThreshold),
    '04-pull-syncing': () => _gesture(
      run: const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 61),
    ),
    '05-sync-failed': () => _gesture(
      run: const SyncRunSnapshot(outcome: SyncFailed('Strap out of range.')),
      failure: BandFailure.unreachable,
    ),
  });
  screenCaptureTests('today/evening', {
    '00-wind-down-in-35-min': () => _screen(openPencilEveningWindDownSoon()),
    '01-wind-down-now': () => _screen(openPencilEveningWindDownNow()),
    '02-sunday-your-week': () => _screen(
      openPencilEveningWindDownSoon()
        ..now = istAt(21, 35, day: 29)
        ..initialDayKey = '2026-11-29',
    ),
  });
  screenCaptureTests('today/today-edges', {
    '00-battery-low': () => _screen(openPencilBatteryLow()),
    '01-offline': () => _screen(openPencilOffline()),
  });
  screenCaptureTests('today/evening-edges', {
    '00-loading': () => _screen(openPencilEveningLoading()),
    '01-failed-to-load': () => _screen(openPencilEveningFailedToLoad()),
    '02-no-day-data': () => _screen(openPencilEveningNoData()),
    '03-offline': () => _screen(openPencilEveningOffline()),
  });
}
