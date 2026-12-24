// ignore_for_file: deprecated_member_use

import 'package:get/get.dart';
import 'package:heliolytics/modules/strap_battery/controllers/strap_battery_controller.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_battery/views/strap_battery_view.dart';
import 'package:heliolytics/routes/release_hidden.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_battery_test_support.dart';

Future<StrapBatteryFixture> _pump(
  WidgetTester tester,
  StrapBatteryFixture fixture, {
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
        child: themed(mode, TdDayState.on, const StrapBatteryView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

List<int> drainingLevels() => const [
  90,
  84,
  78,
  72,
  66,
  60,
  54,
  48,
  42,
  36,
  30,
  24,
  83,
  61,
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  testWidgets('loading shows skeletons and the reading strap note', (
    tester,
  ) async {
    final fixture = StrapBatteryFixture(historyGate: true)
      ..historyCompleter = Completer();
    await _pump(tester, fixture);
    expect(find.text('Battery'), findsOneWidget);
    expect(find.text('LAST 14 DAYS'), findsOneWidget);
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('reading strap'), findsOneWidget);
  });

  testWidgets('loaded shows the level, history, signals and reminder', (
    tester,
  ) async {
    await _pump(tester, StrapBatteryFixture());
    expect(find.text('84'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('~9 days left'), findsOneWidget);
    expect(find.text('Synced 12m ago'), findsOneWidget);
    expect(find.text('LAST 14 DAYS'), findsOneWidget);
    expect(find.text('Level at day end'), findsOneWidget);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('Half'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Charged'), findsWidgets);
    expect(find.text('Charged'), findsWidgets);
    expect(find.text('9%/day'), findsOneWidget);
    expect(find.text('2\u00d7'), findsOneWidget);
    expect(find.text('Remind at 15%'), findsOneWidget);
    expect(find.text('lasts all week'), findsOneWidget);
  });

  testWidgets('offline shows the banner and saved level', (tester) async {
    await _pump(tester, StrapBatteryFixture(offline: true));
    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing saved copy'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Saved 12m ago'), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
  });

  testWidgets('strap away shows out of range and read ago', (tester) async {
    await _pump(
      tester,
      StrapBatteryFixture(
        bandState: const BandSessionSnapshot(),
        syncedAt: batteryNow.subtract(const Duration(hours: 2)),
      ),
    );
    expect(find.text('Strap not connected'), findsOneWidget);
    expect(find.text('Out of range \u00b7 last 84%'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Read 2h ago'), findsOneWidget);
    expect(find.text('Not live'), findsOneWidget);
    expect(find.text('out of range'), findsOneWidget);
  });

  testWidgets('unknown shows no reading and never read', (tester) async {
    await _pump(tester, StrapBatteryFixture(savedLevel: null));
    expect(find.text('Battery unknown'), findsOneWidget);
    expect(find.text('Strap not read yet'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('No reading'), findsOneWidget);
    expect(find.text('Never read'), findsOneWidget);
    expect(find.text('No levels yet'), findsOneWidget);
    expect(find.text('not read yet'), findsOneWidget);
  });

  testWidgets('history failed keeps the level and shows retry', (tester) async {
    await _pump(tester, StrapBatteryFixture(historyError: StateError('cloud')));
    expect(find.text("Couldn't load history"), findsOneWidget);
    expect(find.text("Cloud didn't answer"), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(find.text('No estimate'), findsOneWidget);
    expect(find.text('From strap'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('try again'), findsOneWidget);
  });

  testWidgets('charging shows the charger card', (tester) async {
    await _pump(
      tester,
      StrapBatteryFixture(
        battery: batteryStatus(
          62,
          charge: StrapChargeState.charging,
          chargeMinutes: 70,
          lastChargeAt: DateTime.utc(2026, 12, 11, 15, 10),
        ),
        history: openPencilHistory(
          levels: const [
            96,
            87,
            100,
            78,
            69,
            60,
            51,
            42,
            33,
            24,
            15,
            20,
            30,
            62,
          ],
        ),
      ),
    );
    expect(find.text('62'), findsOneWidget);
    expect(find.text('Full in ~1h 10m'), findsOneWidget);
    expect(find.text('On charger'), findsOneWidget);
    expect(find.text('CHARGING'), findsOneWidget);
    expect(find.text('Wear data paused'), findsOneWidget);
    expect(find.text('topping up'), findsOneWidget);
  });

  testWidgets('critical shows the banner and charge now', (tester) async {
    await _pump(
      tester,
      StrapBatteryFixture(
        battery: batteryStatus(5),
        history: openPencilHistory(drain: 10),
        syncedAt: batteryNow.subtract(const Duration(minutes: 3)),
      ),
    );
    expect(find.text('Critical battery'), findsOneWidget);
    expect(find.text('Stops tracking at 3%'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('~12h left'), findsOneWidget);
    expect(find.text('charge now'), findsOneWidget);
    expect(find.text('~12h'), findsOneWidget);
  });

  testWidgets('low shows snooze and charge tonight', (tester) async {
    await _pump(
      tester,
      StrapBatteryFixture(
        battery: batteryStatus(15),
        reminder: const StrapBatteryReminder(enabled: true, sentAt: null),
      ),
    );
    expect(find.text('Battery low'), findsOneWidget);
    expect(find.text('~1 day left'), findsWidgets);
    expect(find.text('Snooze'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('charge tonight'), findsOneWidget);
  });

  testWidgets('draining fast shows the compare and thirsty strap', (
    tester,
  ) async {
    await _pump(
      tester,
      StrapBatteryFixture(
        battery: batteryStatus(61),
        history: openPencilHistory(
          levels: const [
            96,
            87,
            100,
            78,
            69,
            60,
            51,
            42,
            33,
            24,
            15,
            92,
            83,
            61,
          ],
        ),
        syncedAt: batteryNow.subtract(const Duration(minutes: 5)),
      ),
    );
    expect(find.text('Draining fast'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(find.text('DRAIN PER DAY'), findsOneWidget);
    expect(find.text('Usual'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('All-day SpO2'), findsOneWidget);
    expect(find.text('thirsty strap'), findsOneWidget);
  });

  testWidgets('tapping Retry on history failed retries once', (tester) async {
    final fixture = StrapBatteryFixture(historyError: StateError('cloud'));
    await _pump(tester, fixture);
    fixture.historyCalls = 0;
    await tester.ensureVisible(find.text('Retry').last);
    await tester.tap(find.text('Retry').last);
    await tester.pump();
    expect(fixture.historyCalls, 1);
  });

  testWidgets('tapping Scan on strap away scans once and re-reads', (
    tester,
  ) async {
    final fixture = StrapBatteryFixture(bandState: const BandSessionSnapshot());
    await _pump(tester, fixture);
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(fixture.scans, 1);
  });

  testWidgets('tapping Read on unknown refreshes the level', (tester) async {
    final fixture = StrapBatteryFixture(savedLevel: null);
    await _pump(tester, fixture);
    fixture.batteryRx.value = batteryStatus(42);
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('tapping Snooze records the tap once', (tester) async {
    final fixture = StrapBatteryFixture(battery: batteryStatus(15));
    await _pump(tester, fixture);
    await tester.tap(find.text('Snooze'));
    await tester.pumpAndSettle();
    expect(fixture.snoozeCalls, 1);
  });

  testWidgets('tapping Dismiss hides the critical banner', (tester) async {
    final fixture = StrapBatteryFixture(
      battery: batteryStatus(5),
      history: openPencilHistory(drain: 10),
    );
    await _pump(tester, fixture);
    expect(find.text('Critical battery'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Critical battery'), findsNothing);
  });

  testWidgets('a build outside debug draws no reminder toggle row', (
    tester,
  ) async {
    debugSetRelease(true);
    await _pump(
      tester,
      StrapBatteryFixture(reminder: const StrapBatteryReminder(enabled: true)),
    );

    expect(find.text('LAST 14 DAYS'), findsOneWidget);
    expect(find.byType(TdToggle), findsNothing);
  });

  testWidgets('double tap on the reminder toggle sends once', (tester) async {
    final gate = Completer<StrapBatteryReminder>();
    final fixture = StrapBatteryFixture(
      reminder: const StrapBatteryReminder(enabled: true),
    )..reminderGate = gate;
    await _pump(tester, fixture);
    await tester.tap(find.byType(TdToggle).first);
    await tester.pump();
    await tester.tap(find.byType(TdToggle).first);
    await tester.pump();
    expect(fixture.reminderCalls, [false]);
    gate.complete(const StrapBatteryReminder(enabled: false));
    await tester.pumpAndSettle();
  });

  testWidgets('Snooze is not drawn when there is no reminder', (tester) async {
    final fixture = StrapBatteryFixture(savedLevel: 12);
    await _pump(tester, fixture);
    final controller = Get.find<StrapBatteryController>();
    expect(find.text('Snooze'), findsOneWidget);

    controller.reminder.value = null;
    controller.update();
    await tester.pump();

    expect(find.text('Snooze'), findsNothing);
  });
}
