// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_page_outline.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

void _noop() {}

void main() {
  componentGolden('td_button', {
    'primary icon no': () =>
        const SizedBox(width: 240, child: TdButton(label: 'Save', onPressed: _noop)),
    'primary icon yes': () => const SizedBox(
      width: 240,
      child: TdButton(label: 'Save', icon: TdIcons.check, onPressed: _noop),
    ),
    'secondary icon no': () => const SizedBox(
      width: 240,
      child: TdButton(
        label: 'Save',
        kind: ButtonKind.secondary,
        onPressed: _noop,
      ),
    ),
    'secondary icon yes': () => const SizedBox(
      width: 240,
      child: TdButton(
        label: 'Save',
        icon: TdIcons.check,
        kind: ButtonKind.secondary,
        onPressed: _noop,
      ),
    ),
  });

  openPencilCaptureTests('button', {
    'style-primary-icon-no': () =>
        const SizedBox(width: 240, child: TdButton(label: 'Save', onPressed: _noop)),
    'style-primary-icon-yes': () => const SizedBox(
      width: 240,
      child: TdButton(label: 'Save', icon: TdIcons.check, onPressed: _noop),
    ),
    'style-secondary-icon-no': () => const SizedBox(
      width: 240,
      child: TdButton(
        label: 'Save',
        kind: ButtonKind.secondary,
        onPressed: _noop,
      ),
    ),
    'style-secondary-icon-yes': () => const SizedBox(
      width: 240,
      child: TdButton(
        label: 'Save',
        icon: TdIcons.check,
        kind: ButtonKind.secondary,
        onPressed: _noop,
      ),
    ),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 240, child: child)),
  );

  testWidgets('TdButton fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(TdButton(label: 'Save', onPressed: () => taps++)),
    );

    await tester.tap(find.text('Save'));

    expect(taps, 1);
  });

  for (final (mode, edges) in [(TdMode.light, 1), (TdMode.dark, 0)]) {
    testWidgets('a quiet button on the ${mode.name} page has $edges outline', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: tdTheme(mode, TdDayState.on),
          home: Center(
            child: TdPageOutline(
              child: TdButton(
                label: 'Change',
                kind: ButtonKind.secondary,
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.position == DecorationPosition.foreground &&
              (widget.decoration as BoxDecoration).border != null,
        ),
        findsNWidgets(edges),
      );
      await tester.tap(find.text('Change'));
      expect(taps, 1);
    });
  }

  testWidgets('the quiet 44 px button keeps its height and corner', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const TdButton(
          label: 'Cloud API settings',
          icon: TdIcons.cloud,
          kind: ButtonKind.secondary,
          height: 44,
          radius: TdSize.rXl,
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdButton)).height, 44);
    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(TdButton),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(TdSize.rXl));
  });

  testWidgets('TdButton without onPressed ignores taps', (tester) async {
    await tester.pumpWidget(app(const TdButton(label: 'Save')));

    await tester.tap(find.text('Save'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('TdButton height defaults to 48 and follows a screen height', (
    tester,
  ) async {
    await tester.pumpWidget(app(const TdButton(label: 'Save')));
    expect(tester.getSize(find.byType(TdButton)).height, 48);

    await tester.pumpWidget(app(const TdButton(label: 'Save', height: 56)));
    expect(tester.getSize(find.byType(TdButton)).height, 56);

    await tester.pumpWidget(app(const TdButton.setup(label: 'Save')));
    expect(tester.getSize(find.byType(TdButton)).height, 52);
  });
}
