// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

WearSegmentsDay _servedWear({
  int? wornMin = 540,
  bool partial = true,
  int? thresholdMin = 600,
}) => WearSegmentsDay(
  dayKey: todayKey,
  wornMin: wornMin,
  partial: partial,
  thresholdMin: thresholdMin,
  segments: const [
    WearSegment(start: '06:40', end: '11:50', state: 'worn'),
    WearSegment(start: '11:50', end: '13:10', state: 'charging'),
    WearSegment(start: '13:10', end: '15:20', state: 'worn'),
    WearSegment(start: '15:20', end: '18:00', state: 'off'),
    WearSegment(start: '18:00', end: '19:40', state: 'worn'),
  ],
);

TodayFixture _partialFixture() => TodayFixture()
  ..now = istAt(19, 40)
  ..plan = const SleepPlan()
  ..wear = _servedWear();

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

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a partial day draws the card with its served values', (
    tester,
  ) async {
    await _pump(tester, _partialFixture());

    expect(find.text('Partial day'), findsOneWidget);
    expect(find.text('Strap worn 9h of 13h so far'), findsOneWidget);
    expect(find.text('Why'), findsOneWidget);
    expect(find.text('PARTIAL DAY'), findsNothing);
  });

  testWidgets('Why opens the explained sheet and Got it closes it', (
    tester,
  ) async {
    await _pump(tester, _partialFixture());

    await tester.tap(find.text('Why'));
    await tester.pumpAndSettle();

    expect(find.text('PARTIAL DAY'), findsOneWidget);
    expect(find.text('Worn 9h of 13h'), findsOneWidget);
    expect(find.text('06:40'), findsOneWidget);
    expect(find.text('charging 11:50'), findsOneWidget);
    expect(find.text('off 15:20'), findsOneWidget);
    expect(find.text('19:40'), findsOneWidget);
    expect(find.text('WHAT IT LOWERS'), findsOneWidget);
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('Calories'), findsOneWidget);
    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('Only worn time counts. Charging pauses them.'), findsOneWidget);
    expect(find.text('WHEN A DAY COUNTS AS PARTIAL'), findsOneWidget);
    expect(find.text('Worn under 10h of your day.'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('PARTIAL DAY'), findsNothing);
    expect(find.text('Partial day'), findsOneWidget);
  });

  testWidgets('a full day hides the partial card', (tester) async {
    final fixture = TodayFixture()
      ..now = istAt(19, 40)
      ..plan = const SleepPlan()
      ..wear = _servedWear(
        wornMin: 720,
        partial: false,
        thresholdMin: 600,
      );
    await _pump(tester, fixture);

    expect(find.text('Partial day'), findsNothing);
  });

  testWidgets('the partial card draws in dark mode', (tester) async {
    await _pump(tester, _partialFixture(), mode: TdMode.dark);

    expect(find.text('Partial day'), findsOneWidget);
    expect(find.text('Strap worn 9h of 13h so far'), findsOneWidget);
  });
}
