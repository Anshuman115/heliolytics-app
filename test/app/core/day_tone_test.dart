// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

void main() {
  Future<void> expectTone(
    WidgetTester tester,
    TdMode mode,
    TdColors outside,
    TdColors inside,
  ) async {
    late Color outsideAc;
    late Color insideAc;
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(mode, TdDayState.on),
        home: Column(
          children: [
            Builder(
              builder: (context) {
                outsideAc = context.td.ac;
                return const SizedBox.shrink();
              },
            ),
            DayTone(
              state: TdDayState.off,
              child: Builder(
                builder: (context) {
                  insideAc = context.td.ac;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
    expect(outsideAc, outside.ac);
    expect(insideAc, inside.ac);
  }

  testWidgets('DayTone recolours only its light subtree', (tester) async {
    await expectTone(tester, TdMode.light, TdColors.lightOn, TdColors.lightOff);
  });

  testWidgets('DayTone recolours only its dark subtree', (tester) async {
    await expectTone(tester, TdMode.dark, TdColors.darkOn, TdColors.darkOff);
  });
}
