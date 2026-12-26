// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

/// The OpenPencil masters crop in the 1 px top divider at half its stroke, so the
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
      onTap: () {},
    ),
  ),
);

void main() {
  componentGolden('td_list_row', {
    'value no': () => SizedBox(
      width: 328,
      child: TdListRow(
        icon: TdIcons.stethoscope,
        label: 'Diagnostics',
        onTap: () {},
      ),
    ),
    'value yes': () => SizedBox(
      width: 328,
      child: TdListRow(
        icon: TdIcons.stethoscope,
        label: 'Diagnostics',
        value: 'Connected',
        onTap: () {},
      ),
    ),
    'first row': () => SizedBox(
      width: 328,
      child: TdListRow(
        icon: TdIcons.stethoscope,
        label: 'Diagnostics',
        first: true,
        onTap: () {},
      ),
    ),
  });

  openPencilCaptureTests('list-row', {
    'value-no': () => captureRow(),
    'value-yes': () => captureRow(value: 'Connected'),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 328, child: child)),
  );

  testWidgets('TdListRow draws a chevron only when it can be tapped', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const TdListRow(icon: TdIcons.stethoscope, label: 'Diagnostics')),
    );
    expect(find.byIcon(TdIcons.chevronRight), findsNothing);

    await tester.pumpWidget(
      app(
        TdListRow(
          icon: TdIcons.stethoscope,
          label: 'Diagnostics',
          onTap: () {},
        ),
      ),
    );
    expect(find.byIcon(TdIcons.chevronRight), findsOneWidget);
  });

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
    expect((decoration as BoxDecoration).color, const Color(0xFF161513));
    expect(decoration.shape, BoxShape.circle);
  });

  testWidgets('TdListRow colours the value and takes a widget', (tester) async {
    await tester.pumpWidget(
      app(
        const TdListRow(
          icon: TdIcons.cloud,
          label: 'Cloud API',
          value: 'Required',
          valueColor: Color(0xFF5A7A0C),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('Required'));
    expect(text.style?.color, const Color(0xFF5A7A0C));

    await tester.pumpWidget(
      app(
        const TdListRow(
          icon: TdIcons.keyRound,
          label: 'Auth key',
          valueWidget: TdPill(
            label: 'Required',
            tone: PillTone.well,
            size: PillSize.status,
            dotColor: Color(0xFF5A7A0C),
          ),
        ),
      ),
    );
    expect(find.byType(TdPill), findsOneWidget);
  });

  testWidgets('TdListRow outlines the value dot when asked', (tester) async {
    await tester.pumpWidget(
      app(
        const TdListRow(
          icon: TdIcons.bell,
          label: 'Band alerts',
          value: 'Disconnected',
          valueDotColor: Color(0xFF9A9488),
          valueDotOutlined: true,
        ),
      ),
    );

    final ring = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          (widget.decoration as BoxDecoration?)?.border != null,
    );
    expect(ring, findsOneWidget);
    expect(
      (tester.widget<Container>(ring).decoration as BoxDecoration).shape,
      BoxShape.circle,
    );
  });

  testWidgets('TdListRow without onTap ignores taps', (tester) async {
    await tester.pumpWidget(
      app(const TdListRow(icon: TdIcons.stethoscope, label: 'Diagnostics')),
    );

    await tester.tap(find.text('Diagnostics'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('a row takes a finger 48 px tall and never its neighbour\'s', (
    tester,
  ) async {
    final taps = <String>[];
    Widget row(String label) => TdListRow(
      icon: TdIcons.stethoscope,
      label: label,
      onTap: () => taps.add(label),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: TdTapScope(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row('First'),
                row('Second'),
                const SizedBox(height: 60),
                row('Alone'),
              ],
            ),
          ),
        ),
      ),
    );
    Rect rectOf(String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(TdListRow)),
    );

    final alone = rectOf('Alone');
    expect(alone.height, 33);
    await tester.tapAt(alone.topCenter - const Offset(0, 7));
    await tester.tapAt(alone.bottomCenter + const Offset(0, 7));
    expect(taps, ['Alone', 'Alone']);
    await tester.tapAt(alone.topCenter - const Offset(0, 9));
    expect(taps, hasLength(2));

    taps.clear();
    final second = rectOf('Second');
    await tester.tapAt(second.topCenter - const Offset(0, 1));
    await tester.tapAt(second.topCenter + const Offset(0, 1));
    expect(taps, ['First', 'Second']);
  });
}
