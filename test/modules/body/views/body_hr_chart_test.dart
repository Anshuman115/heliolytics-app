import 'package:flutter/material.dart';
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
}
