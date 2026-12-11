// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/td_list_row.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

/// The Pen masters crop in the 1 px top divider at half its stroke, so the
/// capture starts 0.5 logical px above the row to match the master size.
Widget captureRow({String? value, bool first = false}) => Padding(
  padding: const EdgeInsets.only(top: 0.5),
  child: SizedBox(
    width: 328,
    child: TdListRow(
      icon: TdIcons.stethoscope,
      label: 'Diagnostics',
      value: value,
      first: first,
    ),
  ),
);

void main() {
  componentGolden('td_list_row', {
    'value no': () => const SizedBox(
      width: 328,
      child: TdListRow(icon: TdIcons.stethoscope, label: 'Diagnostics'),
    ),
    'value yes': () => const SizedBox(
      width: 328,
      child: TdListRow(
        icon: TdIcons.stethoscope,
        label: 'Diagnostics',
        value: 'Connected',
      ),
    ),
    'first row': () => const SizedBox(
      width: 328,
      child: TdListRow(
        icon: TdIcons.stethoscope,
        label: 'Diagnostics',
        first: true,
      ),
    ),
  });

  penCaptureTests('list-row', {
    'value-no': () => captureRow(),
    'value-yes': () => captureRow(value: 'Connected'),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 328, child: child)),
  );

  testWidgets('TdListRow fires onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(
        TdListRow(
          icon: TdIcons.stethoscope,
          label: 'Diagnostics',
          onTap: () => taps++,
        ),
      ),
    );

    await tester.tap(find.text('Diagnostics'));

    expect(taps, 1);
  });

  testWidgets('TdListRow draws the value dot only when a colour is given', (
    tester,
  ) async {
    final dot = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints?.maxWidth == 7 &&
          widget.constraints?.maxHeight == 7,
    );

    await tester.pumpWidget(
      app(
        const TdListRow(
          icon: TdIcons.bell,
          label: 'Band alerts',
          value: 'Forwarding',
        ),
      ),
    );
    expect(dot, findsNothing);

    await tester.pumpWidget(
      app(
        const TdListRow(
          icon: TdIcons.bell,
          label: 'Band alerts',
          value: 'Forwarding',
          valueDotColor: Color(0xFF161513),
        ),
      ),
    );
    expect(dot, findsOneWidget);
    final decoration = tester.widget<Container>(dot).decoration!;
    expect(
      (decoration as BoxDecoration).color,
      const Color(0xFF161513),
    );
    expect(decoration.shape, BoxShape.circle);
  });

  testWidgets('TdListRow without onTap ignores taps', (tester) async {
    await tester.pumpWidget(
      app(const TdListRow(icon: TdIcons.stethoscope, label: 'Diagnostics')),
    );

    await tester.tap(find.text('Diagnostics'));

    expect(tester.takeException(), isNull);
  });
}
