// ignore_for_file: deprecated_member_use


import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../body_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  BodyFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const BodyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('latest shows the number, state and today totals', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..latest());

    expect(find.text('HEART RATE'), findsOneWidget);
    expect(find.text('Start live'), findsOneWidget);
    expect(find.text('68'), findsNWidgets(2));
    expect(find.text('LATEST · 14:32'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('MINUTE HEART RATE'), findsOneWidget);
    expect(find.text('964'), findsOneWidget);
    expect(find.text('Helio strap ..A3F2'), findsOneWidget);
    expect(find.text('Synced 12m ago'), findsOneWidget);
  });

  testWidgets('dark theme renders the same Body copy', (tester) async {
    await _pump(tester, BodyFixture()..latest(), mode: TdMode.dark);

    expect(find.text('VITALS'), findsOneWidget);
    expect(find.text('14.2'), findsOneWidget);
    expect(find.text('Low · open'), findsOneWidget);
  });

  testWidgets('live shows the running sample and streaming footer', (
    tester,
  ) async {
    await _pump(
      tester,
      BodyFixture()
        ..latest()
        ..setLive(const LiveHrState(phase: LiveHrPhase.fresh, bpm: 78)),
    );

    expect(find.text('Live'), findsOneWidget);
    expect(find.text('LIVE · NOW'), findsOneWidget);
    expect(find.text('now'), findsOneWidget);
    expect(find.text('Streaming now'), findsOneWidget);
    expect(find.text('Live session'), findsOneWidget);
  });

  testWidgets('connecting waits for the first beat', (tester) async {
    await _pump(
      tester,
      BodyFixture()
        ..latest()
        ..setLive(const LiveHrState(phase: LiveHrPhase.waiting)),
    );

    expect(find.text('Connecting'), findsOneWidget);
    expect(find.text('Waiting for first beat'), findsOneWidget);
    expect(find.text('Linking'), findsOneWidget);
  });

  testWidgets('a failed start shows the toast without a footer', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..latest()..startFailed());

    expect(find.text('Live HR could not start'), findsOneWidget);
    expect(find.text('Synced 12m ago'), findsNothing);
  });

  testWidgets('a failed start says why', (tester) async {
    const reason = 'Wait for sync to finish before live HR';
    await _pump(tester, BodyFixture()..latest()..startFailed(reason));

    expect(find.text(reason), findsOneWidget);
  });

  testWidgets('a lost strap shows the disconnect toast', (tester) async {
    await _pump(tester, BodyFixture()..latest()..strapLost());

    expect(find.text('Strap disconnected. Live stopped'), findsOneWidget);
  });

  testWidgets('resting shows the resting number and overnight baseline', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..resting());

    expect(find.text('RESTING'), findsOneWidget);
    expect(find.text('resting'), findsOneWidget);
    expect(find.text('Nothing measured today.'), findsOneWidget);
    expect(find.text('No minute beats.'), findsOneWidget);
    expect(find.text('OVERNIGHT BASELINE'), findsOneWidget);
    expect(find.text('30 nights'), findsOneWidget);
  });

  testWidgets('no data counts the readings and says the strap saw nothing', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..noData());

    expect(find.text('NO DATA'), findsOneWidget);
    expect(find.text('no beats'), findsOneWidget);
    expect(find.text('3 of 6'), findsOneWidget);
    expect(find.text('No heart rate today.'), findsOneWidget);
    expect(find.text('Strap recorded nothing.'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
  });

  testWidgets('out of range names the off tiles and the server note', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..outOfRange());

    expect(find.text('five off'), findsOneWidget);
    expect(find.text('4 off'), findsOneWidget);
    expect(find.text('high'), findsNWidgets(3));
    expect(find.text('low'), findsOneWidget);
  });

  testWidgets('a note that answers after the day still shows', (tester) async {
    await _pump(tester, BodyFixture()..outOfRange()..notesFail());

    Get.find<BodyController>().dayNotes.value = const DayNotes(
      dayKey: '2026-11-30',
      notes: {BodyController.noteSlot: 'two off'},
    );
    await tester.pump();

    expect(find.text('two off'), findsOneWidget);
  });

  testWidgets('a missing server note leaves the hero note out', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..outOfRange()..notesFail());

    expect(find.text('five off'), findsNothing);
    expect(find.text('HEART RATE'), findsOneWidget);
  });

  testWidgets('an empty day offers a sync', (tester) async {
    await _pump(tester, BodyFixture()..emptyDay());

    expect(find.text('No body data'), findsOneWidget);
    expect(find.text('Mon 30 Nov has no readings.'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
  });

  testWidgets('a failed load offers retry', (tester) async {
    await _pump(tester, BodyFixture()..error());

    expect(find.text('Could not load'), findsOneWidget);
    expect(find.text("Body data didn't arrive."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a building baseline shows its progress', (tester) async {
    await _pump(tester, BodyFixture()..baseline());

    expect(find.text('Building'), findsOneWidget);
    expect(find.text('learning you'), findsOneWidget);
    expect(find.text('Night 3 of 14'), findsOneWidget);
    expect(find.text('Tiers settle at 14 nights.'), findsOneWidget);
  });

  testWidgets('a missing SpO2 reading names the gap', (tester) async {
    await _pump(tester, BodyFixture()..spo2Missing());

    expect(find.text('5 of 6'), findsOneWidget);
    expect(find.text('no SpO2'), findsOneWidget);
    expect(find.text('No SpO2 tonight'), findsOneWidget);
  });

  testWidgets('spot readings list each reading', (tester) async {
    await _pump(tester, BodyFixture()..spotReadings());

    expect(find.text('SPOT READINGS'), findsOneWidget);
    expect(find.text('72 bpm'), findsOneWidget);
    expect(find.text('Stress 34'), findsOneWidget);
    expect(find.text('64 bpm'), findsOneWidget);
  });

  testWidgets('an empty spot list says none today', (tester) async {
    await _pump(tester, BodyFixture()..noSpotReadings());

    expect(find.text('Spot readings'), findsOneWidget);
    expect(find.text('None today'), findsOneWidget);
  });

  testWidgets('the detail window shows its range and extremes', (
    tester,
  ) async {
    await _pump(tester, BodyFixture()..hrDetail());

    expect(find.text('EVERY SECOND'), findsOneWidget);
    expect(find.text('Back to day'), findsOneWidget);
    expect(find.text('10:20-10:30'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
  });

  testWidgets('a window without points says it is not synced', (tester) async {
    await _pump(tester, BodyFixture()..hrDetail(points: false));

    expect(find.text('Not synced yet'), findsOneWidget);
    expect(find.text('Back to day'), findsOneWidget);
  });

  testWidgets('loading shows blocks and a loading footer', (tester) async {
    await _pump(tester, BodyFixture()..loading());

    expect(find.text('Loading'), findsOneWidget);
  });
}
