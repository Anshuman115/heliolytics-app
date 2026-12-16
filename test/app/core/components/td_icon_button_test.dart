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

  openPencilCaptureTests('icon-button', {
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

  testWidgets('the well kind draws the 34 px pill', (tester) async {
    await tester.pumpWidget(
      app(
        const TdIconButton(
          icon: TdIcons.eye,
          kind: IconButtonKind.well,
          size: 34,
        ),
      ),
    );

    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(TdIconButton),
        matching: find.byType(Container),
      ),
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(tester.getSize(find.byType(TdIconButton)), const Size(34, 34));
    expect(
      decoration.color,
      TdColors.of(TdMode.light, TdDayState.on).well,
    );
    expect(decoration.borderRadius, BorderRadius.circular(TdSize.rPill));
    expect(tester.widget<Icon>(find.byIcon(TdIcons.eye)).size, 16);
  });
}
