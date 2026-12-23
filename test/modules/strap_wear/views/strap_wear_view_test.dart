// ignore_for_file: deprecated_member_use

import 'package:mocktail/mocktail.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_wear/controllers/strap_wear_controller.dart';
import 'package:heliolytics/modules/strap_wear/views/strap_wear_view.dart';
import 'package:heliolytics/routes/release_hidden.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_wear_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  StrapWearFixture fixture, {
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
        child: themed(mode, TdDayState.on, const StrapWearView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _offSegments = [
  WearSegment(start: '00:00', end: '14:20', state: 'worn'),
  WearSegment(start: '14:20', end: '21:30', state: 'off'),
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  testWidgets('loading shows the reading wrist note', (tester) async {
    final fixture = StrapWearFixture(todayGate: true)
      ..todayCompleter = Completer();
    await _pump(tester, fixture);
    expect(find.text('Wear'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Loading'), findsWidgets);
    expect(find.text('reading wrist'), findsOneWidget);
    fixture.todayCompleter!.complete(openPencilToday());
    await tester.pumpAndSettle();
  });

  testWidgets('on wrist shows today and the week, no contact quality', (
    tester,
  ) async {
    await _pump(tester, StrapWearFixture());
    expect(find.text('On wrist'), findsOneWidget);
    expect(find.text('20h 40m worn'), findsOneWidget);
    expect(find.text('Full day = 10h+'), findsOneWidget);
    expect(find.text('Off-body reminder'), findsOneWidget);
    expect(find.text('Strap buzzes when removed'), findsOneWidget);
    expect(find.text('Worn'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Good contact'), findsNothing);
    expect(find.text('Weak'), findsNothing);
    expect(find.text('snug fit'), findsNothing);
  });

  testWidgets('worn time and hours follow the served wear segments', (
    tester,
  ) async {
    final served = WearSegmentsDay.fromJson(
      jsonDecode(
            File('assets/fixtures/live/wear-segments.json').readAsStringSync(),
          )
          as Map<String, dynamic>,
    );
    final fixture = StrapWearFixture(
      today: WearSegmentsDay(
        dayKey: '2026-12-11',
        wornMin: served.wornMin,
        partial: served.partial,
        thresholdMin: served.thresholdMin,
        segments: served.segments,
      ),
    );
    await _pump(tester, fixture);
    expect(find.text('22h 30m worn'), findsOneWidget);
    final hours = Get.find<StrapWearController>().hourKinds;
    expect(hours[6], WearHourKind.worn);
    expect(hours[7], WearHourKind.off);
    expect(hours[8], WearHourKind.worn);
  });

  testWidgets('off wrist shows the find banner', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        today: openPencilToday(wornMin: 800, segments: _offSegments),
      ),
    );
    expect(find.text('Off wrist'), findsOneWidget);
    expect(find.text('Strap is off'), findsOneWidget);
    expect(find.text('Tracking paused since 14:20'), findsOneWidget);
    expect(find.text('Find'), findsOneWidget);
    expect(find.text('Off 7h 10m'), findsOneWidget);
    expect(find.text('put it on'), findsOneWidget);
  });

  testWidgets('charging shows the charger state', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        battery: const StrapBatteryStatus(
          flags: 0,
          level: 62,
          chargeState: StrapChargeState.charging,
        ),
      ),
    );
    expect(find.text('Charging'), findsOneWidget);
    expect(find.text('On charger'), findsOneWidget);
    expect(find.text('Wear data paused'), findsOneWidget);
    expect(find.text('see you soon'), findsOneWidget);
  });

  testWidgets('part day shows the gaps banner', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        today: openPencilToday(
          wornMin: 540,
          segments: const [
            WearSegment(start: '00:00', end: '06:40', state: 'worn'),
            WearSegment(start: '06:40', end: '14:00', state: 'off'),
            WearSegment(start: '14:00', end: '18:00', state: 'worn'),
          ],
        ),
      ),
    );
    expect(find.text('Part day'), findsOneWidget);
    expect(find.text('Gaps today'), findsOneWidget);
    expect(find.text('Scores need 10h'), findsOneWidget);
    expect(find.text('9h worn'), findsNWidgets(2));
    expect(find.text('Needs 10h'), findsOneWidget);
    expect(find.text('gaps hurt scores'), findsOneWidget);
  });

  testWidgets('Why explains the part day from the segments, not by retrying', (
    tester,
  ) async {
    final fixture = StrapWearFixture(
      today: openPencilToday(
        wornMin: 540,
        segments: const [
          WearSegment(start: '00:00', end: '06:40', state: 'worn'),
          WearSegment(start: '06:40', end: '14:00', state: 'off'),
          WearSegment(start: '14:00', end: '18:00', state: 'worn'),
        ],
      ),
    );
    await _pump(tester, fixture);
    final reads = fixture.wearCalls;

    await tester.tap(find.text('Why'));
    await tester.pumpAndSettle();

    expect(find.text('9h worn, 1h short of 10h · Off 7h 20m'), findsOneWidget);
    expect(find.text('Scores need 10h'), findsNothing);
    expect(find.text('Why'), findsNothing);
    expect(fixture.wearCalls, reads);

    await tester.tap(find.text('Hide'));
    await tester.pumpAndSettle();

    expect(find.text('Scores need 10h'), findsOneWidget);
    expect(find.text('Why'), findsOneWidget);
  });

  testWidgets('Why names charging and no-signal time and skips the shortfall '
      'when the floor is met', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        today: wearDay(
          '2026-12-11',
          wornMin: 900,
          partial: true,
          segments: const [
            WearSegment(start: '00:00', end: '10:00', state: 'worn'),
            WearSegment(start: '10:00', end: '10:30', state: 'charging'),
            WearSegment(start: '11:00', end: '12:00', state: 'worn'),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Why'));
    await tester.pumpAndSettle();

    expect(
      find.text('15h worn · Charging 30m · No signal 30m'),
      findsOneWidget,
    );
  });

  testWidgets('the threshold copy is 10h for the served 600', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(today: openPencilToday(wornMin: 540, thresholdMin: 600)),
    );
    expect(find.text('Scores need 10h'), findsOneWidget);
    expect(find.text('Needs 10h'), findsOneWidget);
  });

  testWidgets('the threshold copy follows another thresholdMin', (
    tester,
  ) async {
    await _pump(
      tester,
      StrapWearFixture(today: openPencilToday(wornMin: 540, thresholdMin: 720)),
    );
    expect(find.text('Scores need 12h'), findsOneWidget);
    expect(find.text('Needs 12h'), findsOneWidget);
    expect(find.text('Full day = 12h+'), findsOneWidget);
  });

  testWidgets('no data draws no worn text', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        today: openPencilToday(wornMin: null, segments: const []),
      ),
    );
    expect(find.text('No data'), findsOneWidget);
    expect(find.text('Part day'), findsNothing);
    expect(find.text('Gaps today'), findsNothing);
    expect(find.text('No wear data'), findsNWidgets(2));
    expect(find.text('Needs 10h'), findsOneWidget);
    expect(find.textContaining('worn'), findsNothing);
    expect(find.text('0h'), findsNothing);
    expect(find.textContaining('0h worn'), findsNothing);
    expect(find.text('gaps hurt scores'), findsNothing);
  });

  testWidgets('strap away shows unknown and scan', (tester) async {
    await _pump(
      tester,
      StrapWearFixture(
        bandState: const BandSessionSnapshot(),
        syncedAt: wearNow.subtract(const Duration(hours: 2)),
      ),
    );
    expect(find.text('Unknown'), findsOneWidget);
    expect(find.text('Strap not connected'), findsOneWidget);
    expect(find.text('Wear unknown now'), findsOneWidget);
    expect(find.text('Seen 2h ago'), findsOneWidget);
    expect(find.text('Until 22:00'), findsOneWidget);
    expect(find.text('out of range'), findsOneWidget);
  });

  testWidgets('offline shows the saved copy banner', (tester) async {
    await _pump(tester, StrapWearFixture(offline: true));
    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing saved copy'), findsOneWidget);
    expect(find.text('Saved copy'), findsOneWidget);
    expect(find.text('Saved 12m ago'), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
  });

  testWidgets('history failed shows retry', (tester) async {
    await _pump(tester, StrapWearFixture(todayError: StateError('cloud')));
    expect(find.text("Couldn't load wear"), findsOneWidget);
    expect(find.text("Cloud didn't answer"), findsOneWidget);
    expect(find.text('No history'), findsOneWidget);
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.text('try again'), findsOneWidget);
  });

  testWidgets('no permission shows the allow banner', (tester) async {
    await _pump(tester, StrapWearFixture(granted: false));
    expect(find.text('Phone alerts are off'), findsOneWidget);
    expect(find.text('Allow notifications'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('Strap still buzzes'), findsOneWidget);
  });

  testWidgets('the reminder toggle calls the controller once', (tester) async {
    final fixture = StrapWearFixture();
    await _pump(tester, fixture);
    expect(find.text('Off-body reminder'), findsOneWidget);
    await tester.ensureVisible(find.text('Off-body reminder'));
    await tester.tap(find.byType(GestureDetector).last);
    await tester.pumpAndSettle();
    expect(fixture.reminderCalls, [false]);
  });

  testWidgets('a build outside debug keeps the off-body reminder row', (
    tester,
  ) async {
    debugSetRelease(true);
    await _pump(tester, StrapWearFixture());

    expect(find.text('Off-body reminder'), findsOneWidget);
  });

  testWidgets('find starts once and a second tap stops it', (tester) async {
    final fixture = StrapWearFixture(
      today: openPencilToday(wornMin: 800, segments: _offSegments),
    )..findGate = Completer<void>();
    await _pump(tester, fixture);
    expect(find.text('Find'), findsOneWidget);
    await tester.tap(find.text('Find'));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(fixture.findCalls, 1);
    fixture.findGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('scan on strap away calls the controller', (tester) async {
    final fixture = StrapWearFixture(bandState: const BandSessionSnapshot());
    await _pump(tester, fixture);
    expect(find.text('Scan'), findsOneWidget);
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(fixture.scans, 1);
    expect(find.text('Strap not connected'), findsOneWidget);
  });

  testWidgets('a reminder the strap refuses says why', (tester) async {
    final fixture = StrapWearFixture();
    when(
      () => fixture.offBodyService.setBuzz(any()),
    ).thenAnswer((_) async => throw const BandUnavailable('Turn Bluetooth on'));
    await _pump(tester, fixture);
    final controller = Get.find<StrapWearController>();

    await controller.setReminderEnabled(false);
    await tester.pump();

    expect(find.text("Couldn't change. Turn Bluetooth on"), findsOneWidget);
  });

  testWidgets('Allow opens settings once Android stops asking', (tester) async {
    final fixture = StrapWearFixture(granted: false)
      ..blocked = true
      ..grantOnRequest = false;
    await _pump(tester, fixture);

    await tester.tap(find.text('Allow'));
    await tester.pump();
    await tester.pump();

    expect(fixture.settingsOpened, 1);
  });
}
