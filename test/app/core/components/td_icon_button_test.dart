// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_icon_button', {
    'card': () => const TdIconButton(icon: TdIcons.chevronLeft),
    'ink': () => const TdIconButton(
      icon: TdIcons.chevronsUpDown,
      kind: IconButtonKind.ink,
    ),
  });

  penCaptureTests('icon-button', {
    'style-card': () => const TdIconButton(icon: TdIcons.chevronLeft),
    'style-ink': () => const TdIconButton(
      icon: TdIcons.chevronsUpDown,
      kind: IconButtonKind.ink,
    ),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: child),
  );

  testWidgets('TdIconButton fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(
        TdIconButton(
          icon: TdIcons.chevronLeft,
          onPressed: () => taps++,
        ),
      ),
    );

    await tester.tap(find.byType(TdIconButton));

    expect(taps, 1);
  });

  testWidgets('TdIconButton without onPressed ignores taps', (tester) async {
    await tester.pumpWidget(
      app(const TdIconButton(icon: TdIcons.chevronLeft)),
    );

    await tester.tap(find.byType(TdIconButton));

    expect(tester.takeException(), isNull);
  });
}
