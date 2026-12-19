// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_stuck_sync.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  TodayFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const TodayView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpChip(
  WidgetTester tester,
  TodayFixture fixture,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  if (Get.isRegistered<TodayController>()) {
    Get.delete<TodayController>(force: true);
  }
  final controller = fixture.put();
  Get.put(controller);
  addTearDown(() => Get.delete<TodayController>(force: true));
  await controller.load();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(
          TdMode.light,
          TdDayState.on,
          Padding(
            padding: const EdgeInsets.all(16),
            child: TodayStuckTopBar(
              controller: controller,
              state: TodayPageState.goodMorning,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TodayFixture _waitingFixture() => TodayFixture()
  ..now = istAt(7, 50)
  ..metric = ((key) => DayMetric(dayKey: key))
  ..activities = []
  ..sleep = null
  ..lastSyncedAt = istAt(7, 42, day: 29);

TodayFixture _failedSyncFixture({int minute = 20}) => TodayFixture()
  ..now = istAt(13, minute)
  ..lastSyncedAt = istAt(9, 40)
  ..syncRun = Rx(
    SyncRunSnapshot(
      outcome: const SyncFailed('stopped'),
      startedAt: istAt(13, 5),
    ),
  )
  ..bandState = Rx(
    const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
  );

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('last night still on strap draws the waiting frame', (
    tester,
  ) async {
    await _pump(tester, _waitingFixture());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsWidgets);
    expect(find.text('07:50'), findsOneWidget);
    expect(find.text('On strap'), findsOneWidget);
    expect(find.text('Keep it near your phone.'), findsOneWidget);
    expect(find.text('Last tried 07:42'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('BODY THIS MORNING'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('Still on strap'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
  });

  testWidgets('retrying draws progress and hang on', (tester) async {
    final fixture = _waitingFixture()
      ..now = istAt(7, 51)
      ..syncRun = Rx(
        const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 42),
      );
    await _pump(tester, fixture);

    expect(find.text('Syncing'), findsOneWidget);
    expect(find.text('On strap'), findsOneWidget);
    expect(find.text('Pulling last night in.'), findsOneWidget);
    expect(find.text('42%'), findsOneWidget);
    expect(find.text('hang on'), findsOneWidget);
    expect(find.text('BODY THIS MORNING'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('Syncing\u2026'), findsOneWidget);
    expect(find.text('Sync now'), findsNothing);
    expect(find.text('Syncing strap \u00b7 42%'), findsNothing);
  });

  testWidgets('a long read shows pages in place of the percentage', (
    tester,
  ) async {
    final fixture = _waitingFixture()
      ..now = istAt(7, 51)
      ..syncRun = Rx(
        const SyncRunSnapshot(
          phase: SyncPhase.fetching,
          progressPct: 42,
          kind: SyncKind.workouts,
          kindPosition: 3,
          kindTotal: 16,
          pages: 12,
          bytes: 1153433,
        ),
      );
    await _pump(tester, fixture);

    expect(find.text('12 pages'), findsOneWidget);
    expect(find.text('42%'), findsNothing);
    expect(find.text('hang on'), findsOneWidget);
  });

  testWidgets('the banner shows the last confirmed sync, not the last fetch', (
    tester,
  ) async {
    final fixture = _failedSyncFixture();
    // The strap fetch ended at 13:15 but its upload failed.
    when(
      () => fixture.auth.readLastFetchAt(),
    ).thenAnswer((_) async => istAt(13, 15));
    await _pump(tester, fixture);

    expect(find.text('Showing 09:40 \u00b7 last good sync'), findsOneWidget);
    expect(find.textContaining('13:15'), findsNothing);
  });

  testWidgets('a failed sync keeps the populated day under its banner', (
    tester,
  ) async {
    await _pump(tester, _failedSyncFixture());

    expect(find.text('Not synced'), findsOneWidget);
    expect(find.text("Couldn't sync"), findsOneWidget);
    expect(find.text('Showing 09:40 \u00b7 last good sync'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('NOT SYNCED'), findsNothing);
    expect(find.text('Data since 09:40 still on strap.'), findsNothing);
    expect(find.text('On strap'), findsNothing);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('54'), findsOneWidget);
    expect(find.text('+0.1'), findsOneWidget);
    expect(find.text('14.2'), findsOneWidget);
    expect(find.text('97%'), findsOneWidget);
    expect(find.text('11,240'), findsOneWidget);
  });

  testWidgets('an unreachable strap keeps the day under one banner', (
    tester,
  ) async {
    final fixture = _failedSyncFixture(minute: 21)
      ..bandState = Rx(
        const BandSessionSnapshot(failure: BandFailure.unreachable),
      );
    await _pump(tester, fixture);

    expect(find.text('Not synced'), findsOneWidget);
    expect(find.text("Couldn't sync"), findsOneWidget);
    expect(find.text('3h ago'), findsNothing);
    expect(find.text('Strap not connected'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
  });

  testWidgets('strap chip draws each of the ten states', (tester) async {
    final connected = TodayFixture()
      ..battery = 84
      ..bandState = Rx(
        const BandSessionSnapshot(linkState: BandLinkState.connected),
      );
    await _pumpChip(tester, connected);
    expect(find.text('84%'), findsOneWidget);

    final low = TodayFixture()
      ..battery = 12
      ..bandState = Rx(
        const BandSessionSnapshot(linkState: BandLinkState.connected),
      );
    await _pumpChip(tester, low);
    expect(find.text('12%'), findsOneWidget);

    final charging = TodayFixture()
      ..battery = 80
      ..batteryStatus = const StrapBatteryStatus(
        flags: 1,
        level: 80,
        chargeState: StrapChargeState.charging,
      )
      ..bandState = Rx(
        const BandSessionSnapshot(linkState: BandLinkState.connected),
      );
    await _pumpChip(tester, charging);
    expect(find.text('Charging 80%'), findsOneWidget);

    final unknown = TodayFixture()
      ..battery = null
      ..bandState = Rx(
        const BandSessionSnapshot(linkState: BandLinkState.connected),
      );
    await _pumpChip(tester, unknown);
    expect(find.text('Connected'), findsOneWidget);

    final failing = TodayFixture()
      ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped')))
      ..bandState = Rx(
        const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
      );
    await _pumpChip(tester, failing);
    expect(find.text('Not synced'), findsOneWidget);

    final syncing = TodayFixture()
      ..syncRun = Rx(
        const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 40),
      );
    await _pumpChip(tester, syncing);
    expect(find.text('Syncing'), findsOneWidget);

    final seen = TodayFixture()
      ..lastSyncedAt = fixedNow().subtract(const Duration(minutes: 5));
    await _pumpChip(tester, seen);
    expect(find.text('5 min ago'), findsOneWidget);

    final never = TodayFixture()..noLastFetch = true;
    await _pumpChip(tester, never);
    expect(find.text('Not connected'), findsOneWidget);

    final connecting = TodayFixture()
      ..bandState = Rx(
        const BandSessionSnapshot(linkState: BandLinkState.connecting),
      );
    await _pumpChip(tester, connecting);
    expect(find.text('Connecting'), findsOneWidget);

    final unpaired = TodayFixture()
      ..bandState = Rx(
        const BandSessionSnapshot(failure: BandFailure.notPaired),
      );
    await _pumpChip(tester, unpaired);
    expect(find.text('No strap'), findsOneWidget);
  });
}
