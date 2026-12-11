// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_round_control.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

Widget _app(Widget child) => MaterialApp(
  home: themed(
    TdMode.light,
    TdDayState.on,
    Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  testWidgets('a round control draws its label and runs its tap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        TdRoundControl(
          fill: RoundControlFill.card,
          icon: TdIcons.flag,
          iconSize: 22,
          size: 60,
          label: 'Lap',
          onTap: () => taps++,
        ),
      ),
    );

    expect(find.text('Lap'), findsOneWidget);
    expect(find.byIcon(TdIcons.flag), findsOneWidget);

    await tester.tap(find.text('Lap'));
    expect(taps, 1);
  });

  testWidgets('holding to the end completes once', (tester) async {
    var completes = 0;
    double? lastProgress;
    await tester.pumpWidget(
      _app(
        TdHoldControl(
          label: 'Hold to stop',
          duration: const Duration(milliseconds: 700),
          onComplete: () => completes++,
          onProgress: (value) => lastProgress = value,
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(TdIcons.square)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 300));
    expect(lastProgress, greaterThan(0.3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(completes, 1);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(completes, 1);
  });

  testWidgets('letting go early cancels the hold', (tester) async {
    var completes = 0;
    var cancels = 0;
    await tester.pumpWidget(
      _app(
        TdHoldControl(
          label: 'Hold to stop',
          duration: const Duration(milliseconds: 700),
          onComplete: () => completes++,
          onCancel: () => cancels++,
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(TdIcons.square)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 600));

    expect(cancels, 1);
    expect(completes, 0);
  });
}
