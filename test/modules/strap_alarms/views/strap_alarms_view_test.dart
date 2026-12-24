// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap_alarms/views/strap_alarms_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/fake_alarm_strap.dart';
import '../strap_alarms_test_support.dart';

Future<AlarmsFixture> _pump(
  WidgetTester tester,
  AlarmsFixture fixture, {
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
        child: themeWithoutMaterial(
          mode,
          TdDayState.on,
          const StrapAlarmsView(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('list shows the next alarm, the slots and quiet wake-up', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture());
    expect(find.text('Alarms'), findsOneWidget);
    expect(find.text('06:30'), findsWidgets);
    expect(find.text('Weekdays'), findsWidgets);
    expect(find.text('ON THE STRAP'), findsOneWidget);
    expect(find.text('Read just now'), findsOneWidget);
    expect(find.text('08:00'), findsWidgets);
    expect(find.text('Weekends'), findsWidgets);
    expect(find.text('14:20'), findsOneWidget);
    expect(find.text('Mon, Wed'), findsOneWidget);
    expect(find.text('quiet wake-up'), findsOneWidget);
    expect(find.text('Add alarm'), findsOneWidget);
    expect(find.text('Delete all'), findsOneWidget);
    expect(find.text('Tap the strap front to stop.'), findsOneWidget);
  });

  testWidgets('an alarm later today is the next one', (tester) async {
    // 14:30 on Friday: 14:40 is ten minutes ahead, not next Monday.
    await _pump(
      tester,
      AlarmsFixture(
        seeds: const [
          (hour: 14, minute: 40, mask: weekdaysMask, enabled: true),
          (hour: 23, minute: 0, mask: 0x7F, enabled: true),
        ],
      ),
    );
    expect(find.text('next \u00b7 Fri'), findsOneWidget);
    expect(find.text('14:40'), findsNWidgets(2));
  });

  testWidgets('the headline stays Off behind the sheet for a new alarm', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture(seeds: allOffSeeds));
    await tester.tap(find.text('Add alarm'));
    await tester.pumpAndSettle();
    expect(find.text('NEW ALARM'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('3 silent'), findsOneWidget);
  });

  testWidgets('all off shows Off, the silent chip and sleeping in', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture(seeds: allOffSeeds));
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('3 silent'), findsOneWidget);
    expect(find.text('Nothing will buzz.'), findsOneWidget);
    expect(find.text('sleeping in'), findsOneWidget);
  });

  testWidgets('empty shows None, the empty card and nothing set', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture(seeds: const []));
    expect(find.text('None'), findsOneWidget);
    expect(find.text('no alarms'), findsOneWidget);
    expect(find.text('Add one to wake softly.'), findsOneWidget);
    expect(find.text('No alarms on the strap.'), findsOneWidget);
    expect(find.text('nothing set'), findsOneWidget);
  });

  testWidgets('reading shows skeletons and the reading strap line', (
    tester,
  ) async {
    final fixture = AlarmsFixture()..strap.gate = Completer<void>();
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themeWithoutMaterial(
            TdMode.light,
            TdDayState.on,
            const StrapAlarmsView(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('ON THE STRAP'), findsOneWidget);
    expect(find.text('Reading\u2026'), findsOneWidget);
    expect(find.text('Reading strap\u2026'), findsOneWidget);
    fixture.strap.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('read failed shows the banner, missing rows and no answer', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture(unreadable: true));
    expect(find.text("Couldn't read strap"), findsOneWidget);
    expect(find.text("It didn't answer."), findsOneWidget);
    expect(find.text('Try again'), findsWidgets);
    expect(find.text('not read'), findsOneWidget);
    expect(find.text('Not read'), findsOneWidget);
    expect(find.text('no answer'), findsOneWidget);
    expect(find.text('Alarms stay on the strap.'), findsOneWidget);
  });

  testWidgets('offline shows the banner, last read rows and out of range', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture(bandState: unlinked));
    expect(find.text('Strap disconnected'), findsOneWidget);
    expect(find.text('Showing last read \u00b7 just now'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('last read'), findsOneWidget);
    expect(find.text('out of range'), findsOneWidget);
    expect(find.text('Connect to change alarms.'), findsOneWidget);
  });

  testWidgets('Add alarm opens the edit sheet with Cancel and Save', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('Add alarm'));
    await tester.pumpAndSettle();
    expect(find.text('NEW ALARM'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('NEW ALARM')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('REPEAT'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('weekdays'.toUpperCase()), findsNothing);
  });

  testWidgets('tapping a slot opens the sheet with Delete alarm', (
    tester,
  ) async {
    await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('08:00').last);
    await tester.pumpAndSettle();
    expect(find.text('EDIT ALARM'), findsOneWidget);
    expect(find.text('Delete alarm'), findsOneWidget);
  });

  testWidgets('Cancel closes the sheet', (tester) async {
    await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('Add alarm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('NEW ALARM'), findsNothing);
    expect(find.text('quiet wake-up'), findsOneWidget);
  });

  testWidgets('Save on a new alarm adds one alarm to the strap', (
    tester,
  ) async {
    final fixture = await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('Add alarm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('NEW ALARM'), findsNothing);
    expect(fixture.strap.opcodeCount(0x03), 1);
    expect(
      hexOf(fixture.strap.writes.single),
      '03 01 04 03 07 00 1f 00 00 00 01 00',
    );
  });

  testWidgets('Delete all asks, then clears every alarm', (tester) async {
    final fixture = await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();
    expect(find.text('Delete all alarms?'), findsOneWidget);
    expect(find.text('Removes every alarm from the strap.'), findsOneWidget);
    await tester.tap(find.text('Delete all').last);
    await tester.pumpAndSettle();
    expect(fixture.strap.opcodeCount(0x0b), 1);
    expect(fixture.strap.records, isEmpty);
    expect(find.text('Delete all alarms?'), findsNothing);
  });

  testWidgets('Cancel in the dialog keeps the alarms', (tester) async {
    final fixture = await _pump(tester, AlarmsFixture());
    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fixture.strap.opcodeCount(0x0b), 0);
    expect(find.text('Delete all alarms?'), findsNothing);
  });

  testWidgets('a landed toggle shows the saved toast', (tester) async {
    final fixture = await _pump(tester, AlarmsFixture());
    await tester.tap(find.byType(TdToggle).at(1));
    await tester.pumpAndSettle();
    expect(fixture.strap.writes.single[1], 1);
    expect(fixture.strap.writes.single[2], 0x00);
    expect(find.text('Alarm saved'), findsOneWidget);
  });

  testWidgets('a second toggle tap while saving sends once', (tester) async {
    final gate = Completer<void>();
    final fixture = AlarmsFixture();
    await _pump(tester, fixture);
    fixture.strap.gate = gate;
    await tester.tap(find.byType(TdToggle).at(1));
    await tester.pump();
    await tester.tap(find.byType(TdToggle).at(2));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(fixture.strap.writes, hasLength(1));
    expect(find.text('Alarm saved'), findsOneWidget);
  });

  testWidgets('a failed save shows the error line and Retry resends', (
    tester,
  ) async {
    final fixture = AlarmsFixture()..strap.writeStatus = 2;
    await _pump(tester, fixture);
    await tester.tap(find.text('08:00').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text("Strap didn't answer."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    final before = fixture.strap.writes.length;
    fixture.strap.writeStatus = 1;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(fixture.strap.writes, hasLength(before + 1));
    expect(find.text("Strap didn't answer."), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('a failed switch on the list says so and Retry resends', (
    tester,
  ) async {
    final fixture = AlarmsFixture()..strap.writeStatus = 2;
    await _pump(tester, fixture);
    await tester.tap(find.byType(TdToggle).first);
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsOneWidget);

    fixture.strap.writeStatus = 1;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsNothing);
  });

  testWidgets('Android back closes the alarm sheet', (tester) async {
    final fixture = await _pump(tester, AlarmsFixture());
    fixture.controller.openAlarm();
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(fixture.controller.alarmSheetOpen.value, isFalse);
  });

  testWidgets('Try again after a failed read reads again', (tester) async {
    final fixture = AlarmsFixture(unreadable: true);
    await _pump(tester, fixture);
    fixture.strap.silentLists = 0;
    await tester.tap(find.text('Try again').last);
    await tester.pumpAndSettle();
    expect(find.text('quiet wake-up'), findsOneWidget);
  });

  testWidgets('Connect asks the strap once while busy', (tester) async {
    final fixture = AlarmsFixture(bandState: unlinked)
      ..connectCompleter = Completer();
    await _pump(tester, fixture);
    await tester.tap(find.text('Connect'));
    await tester.pump();
    await tester.tap(find.text('Connecting\u2026'));
    await tester.pump();
    expect(fixture.connectCalls, 1);
    fixture.connectCompleter!.complete(const SyncNothingNew());
    await tester.pumpAndSettle();
    expect(fixture.connectCalls, 1);
  });

  testWidgets('dark list state draws the same words', (tester) async {
    await _pump(tester, AlarmsFixture(), mode: TdMode.dark);
    expect(find.text('quiet wake-up'), findsOneWidget);
    expect(find.text('Add alarm'), findsOneWidget);
  });
}
