import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/body/views/body_hr_chart.dart';

import '../../../core/support/component_harness.dart';

void main() {
  test('a sample sits at its time of the IST day', () {
    expect(dayFraction(DateTime.utc(2026, 12, 23, 18, 30)), 0);
    expect(dayFraction(DateTime.utc(2026, 12, 24, 6, 30)), 0.5);
  });

  testWidgets('a tap opens the reading drawn there, not one of the same share', (
    tester,
  ) async {
    int? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 240,
            child: themed(
              TdMode.light,
              TdDayState.on,
              BodyHrChart(
                values: const [60, 70, 80],
                // A day read until 04:00.
                positions: const [0, 2 / 24, 4 / 24],
                height: 80,
                summary: 'Heart rate',
                onTapIndex: (index) => tapped = index,
              ),
            ),
          ),
        ),
      ),
    );
    final chart = tester.getTopLeft(find.byType(BodyHrChart));

    await tester.tapAt(chart + const Offset(22, 40));
    expect(tapped, 1);
    await tester.tapAt(chart + const Offset(200, 40));
    expect(tapped, 2);
  });

  Future<void> pump(WidgetTester tester, BodyHrChart chart) =>
      tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 240,
              child: themed(TdMode.light, TdDayState.on, chart),
            ),
          ),
        ),
      );

  Finder painted() => find.descendant(
    of: find.byType(BodyHrChart),
    matching: find.byType(CustomPaint),
  );

  testWidgets('a step over the limit is blank and a lone reading is a dot', (
    tester,
  ) async {
    const minute = 1 / 1440;
    await pump(
      tester,
      const BodyHrChart(
        values: [60, 62, 90],
        // The second step is exactly 1.5 minutes, the third is hours.
        positions: [0.1, 0.1 + 1.5 * minute, 0.5],
        maxStep: 1.5 * minute + 1e-9,
        height: 80,
        summary: 'Heart rate',
      ),
    );
    expect(
      painted(),
      paints
        ..circle(x: 120, radius: 2)
        ..path(),
    );
    // Nothing is drawn across the blank hours.
    expect(
      painted(),
      paints..path(
        includes: const [Offset(24, 74)],
        excludes: const [Offset(60, 60), Offset(100, 40)],
      ),
    );
  });

  testWidgets('a screen reader steps through measured readings and opens one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    int? opened;
    await pump(
      tester,
      BodyHrChart(
        values: const [60, 70, 80],
        positions: const [0.1, 0.2, 0.9],
        height: 80,
        summary: 'Heart rate, low 60, high 80 bpm',
        readingAt: (index) => 'reading $index',
        onTapIndex: (index) => opened = index,
      ),
    );
    final node = find.bySemanticsLabel('Heart rate, low 60, high 80 bpm');
    expect(
      tester.getSemantics(node),
      isSemantics(
        value: 'reading 2',
        decreasedValue: 'reading 1',
        hasDecreaseAction: true,
        hasIncreaseAction: false,
        hasTapAction: true,
      ),
    );

    tester.semantics.performAction(
      find.semantics.byLabel('Heart rate, low 60, high 80 bpm'),
      SemanticsAction.decrease,
    );
    await tester.pump();
    expect(tester.getSemantics(node), isSemantics(value: 'reading 1'));

    tester.semantics.performAction(
      find.semantics.byLabel('Heart rate, low 60, high 80 bpm'),
      SemanticsAction.tap,
    );
    expect(opened, 1);
    handle.dispose();
  });

  testWidgets('a chart that takes no taps offers no actions', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      const BodyHrChart(values: [60, 70], height: 80, summary: 'Live'),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Live')),
      isSemantics(
        hasIncreaseAction: false,
        hasDecreaseAction: false,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  });
}
