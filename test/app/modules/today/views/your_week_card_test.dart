// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/modules/today/views/your_week_card.dart';

import '../../../../app/core/support/component_harness.dart';

const String _weekStart = '2026-11-23';
const String _sunday = '2026-11-29';

List<WeekSummaryDay> _days({
  int recorded = 7,
  int steps = 2200,
  int goalDays = 5,
}) => [
  for (var i = 0; i < 7; i++)
    WeekSummaryDay(
      dayKey: shiftDayKey(_weekStart, i),
      recorded: i < recorded,
      steps: i < recorded ? steps : null,
      goalMet: i < goalDays,
    ),
];

WeekSummary _summary({
  int recorded = 7,
  int steps = 2200,
  int goalDays = 5,
  int lastWeekSteps = 13750,
}) => WeekSummary(
  weekStart: _weekStart,
  days: _days(recorded: recorded, steps: steps, goalDays: goalDays),
  lastWeek: WeekSummaryLastWeek(steps: lastWeekSteps),
);

Future<void> _pump(WidgetTester tester, Widget card) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: 328,
          child: themed(TdMode.light, TdDayState.on, card),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('draws the compare line and the days at goal', (tester) async {
    await _pump(
      tester,
      YourWeekCard(week: _summary(), dayKey: _sunday, stepGoal: 2000),
    );
    expect(find.text('YOUR WEEK'), findsOneWidget);
    expect(find.text('+12% steps'), findsOneWidget);
    expect(find.text('5 of 7 days at goal'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
  });

  testWidgets('a rough week draws the drop', (tester) async {
    await _pump(
      tester,
      YourWeekCard(
        week: _summary(steps: 600, lastWeekSteps: 5833),
        dayKey: _sunday,
        stepGoal: 2000,
      ),
    );
    expect(find.text('−28% steps'), findsOneWidget);
  });

  testWidgets('four recorded days draw the count instead', (tester) async {
    await _pump(
      tester,
      YourWeekCard(
        week: _summary(recorded: 4, goalDays: 2),
        dayKey: _sunday,
        stepGoal: 2000,
      ),
    );
    expect(find.text('4 days recorded'), findsOneWidget);
    expect(find.text('Too few days to compare'), findsOneWidget);
  });

  testWidgets('a flat week drops the compare line', (tester) async {
    await _pump(
      tester,
      YourWeekCard(
        week: _summary(lastWeekSteps: 15000),
        dayKey: _sunday,
        stepGoal: 2000,
      ),
    );
    expect(find.text('+3% steps'), findsNothing);
    expect(find.text('5 of 7 days at goal'), findsOneWidget);
  });

  testWidgets('a tap opens the week story', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      YourWeekCard(
        week: _summary(),
        dayKey: _sunday,
        stepGoal: 2000,
        onOpen: () => opened++,
      ),
    );
    await tester.tap(find.text('YOUR WEEK'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('a week that has not loaded draws nothing', (tester) async {
    await _pump(tester, const YourWeekCard(week: null, dayKey: _sunday));
    expect(find.text('YOUR WEEK'), findsNothing);
  });
}
