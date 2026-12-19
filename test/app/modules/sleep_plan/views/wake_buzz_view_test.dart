// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_view.dart';

import '../../../../support/fake_alarm_strap.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'sleep_rows_test_support.dart';

Future<void> _pump(WidgetTester tester, Widget view) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, view),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the off state draws Off, the days and no pattern or trash', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.off().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.off);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Strap buzzes at wake time'), findsOneWidget);
    expect(find.text('plan wake is 06:30'), findsOneWidget);
    expect(find.text('Rise'), findsNothing);
    expect(find.text('Follow plan'), findsNothing);
    expect(find.byType(TdToggle), findsNWidgets(2));
  });

  testWidgets('the on state draws the alarm time, days and both switches', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.on().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.on);
    expect(find.text('06:30'), findsWidgets);
    expect(find.text('Tap the strap to stop it'), findsOneWidget);
    expect(find.text('Weekdays'), findsWidgets);
    expect(find.text('Smart wake'), findsOneWidget);
    expect(find.text('tap the strap to stop'), findsOneWidget);
  });

  testWidgets('the strap lost state draws the banner and the retry', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.strapLost().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.strapLost);
    expect(find.text('not on strap'), findsOneWidget);
    expect(find.text('Strap not found'), findsOneWidget);
    expect(find.text('Find'), findsOneWidget);
    expect(find.text('Retry on strap'), findsOneWidget);
  });

  testWidgets('an alarm read that failed draws not read, never no alarms', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.notRead().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.notRead);
    expect(find.text('Not read yet'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('no alarms'), findsNothing);
  });

  testWidgets('a strap with no alarm draws no alarms and Add alarm', (
    tester,
  ) async {
    WakeBuzzFixture.noAlarms().put();

    await _pump(tester, const WakeBuzzView());

    expect(find.text('no alarms'), findsOneWidget);
    expect(find.text('Add alarm'), findsOneWidget);
  });

  testWidgets('several alarms: the picker names each and a tap picks one', (
    tester,
  ) async {
    final fixture = WakeBuzzFixture.several();
    final controller = fixture.put();

    await _pump(tester, const WakeBuzzView());
    expect(find.text('07:15'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('wake-alarm-1')));
    await tester.pumpAndSettle();

    expect(controller.selected!.time, '07:15');
    expect(controller.selected!.smartWake, isFalse);
  });

  testWidgets('smart wake that the strap lacks is off and says so', (
    tester,
  ) async {
    final fixture = WakeBuzzFixture.noSmartWake();
    fixture.put();

    await _pump(tester, const WakeBuzzView());
    await tester.tap(find.byType(TdToggle).last);
    await tester.pumpAndSettle();

    expect(find.text('Not supported on this strap'), findsOneWidget);
    expect(fixture.strap.writes, isEmpty);
  });

  testWidgets('turning the buzz switch on writes the enabled bit', (
    tester,
  ) async {
    final fixture = WakeBuzzFixture.off();
    final controller = fixture.put();

    await _pump(tester, const WakeBuzzView());
    await tester.tap(find.byType(TdToggle).first);
    await tester.pumpAndSettle();

    expect(controller.pageState, WakeBuzzPageState.on);
    expect(
      hexOf(fixture.strap.writes.single),
      '07 01 04 00 06 1e 1f 00 00 00 01 00',
    );
  });
}
