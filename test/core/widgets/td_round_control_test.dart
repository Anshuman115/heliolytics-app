// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_round_control.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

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
          fill: RoundControlFill.ink,
          icon: TdIcons.pause,
          iconSize: 22,
          size: 60,
          label: 'Pause',
          onTap: () => taps++,
        ),
      ),
    );

    expect(find.text('Pause'), findsOneWidget);
    expect(find.byIcon(TdIcons.pause), findsOneWidget);

    await tester.tap(find.text('Pause'));
    expect(taps, 1);
  });
}
