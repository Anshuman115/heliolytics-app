// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_pill', {
    for (final tone in PillTone.values)
      '${tone.name} no icon': () => TdPill(label: 'Push', tone: tone),
    for (final tone in PillTone.values)
      '${tone.name} icon': () =>
          TdPill(label: 'Push', icon: TdIcons.check, tone: tone),
  });

  penCaptureTests('pill', {
    'tone-accent-icon-no': () =>
        const SizedBox(width: 53, child: TdPill(label: 'Push')),
    'tone-accent-icon-yes': () => const SizedBox(
      width: 71,
      child: TdPill(label: 'Push', icon: TdIcons.check),
    ),
    'tone-well-icon-no': () => const SizedBox(
      width: 53,
      child: TdPill(label: 'Push', tone: PillTone.well),
    ),
    'tone-well-icon-yes': () => const SizedBox(
      width: 71,
      child: TdPill(label: 'Push', icon: TdIcons.check, tone: PillTone.well),
    ),
    'tone-ink-icon-no': () => const SizedBox(
      width: 53,
      child: TdPill(label: 'Push', tone: PillTone.ink),
    ),
    'tone-ink-icon-yes': () => const SizedBox(
      width: 71,
      child: TdPill(label: 'Push', icon: TdIcons.check, tone: PillTone.ink),
    ),
  });

  testWidgets('TdPill labelColor overrides the tone foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: TdPill(
              label: 'no reading',
              tone: PillTone.well,
              labelColor: TdColors.lightOn.mut,
            ),
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('no reading')).style!.color,
      TdColors.lightOn.mut,
    );
  });

  testWidgets('TdPill sizes match Pen heights', (tester) async {
    Future<Size> measure(Widget pill) async {
      await tester.pumpWidget(
        MaterialApp(
          home: themed(
            TdMode.light,
            TdDayState.on,
            Center(
              child: SizedBox(width: 328, child: Align(child: pill)),
            ),
          ),
        ),
      );
      return tester.getSize(find.byType(TdPill));
    }

    expect((await measure(const TdPill(label: 'Push'))).height, 27);
    expect(
      (await measure(
        const TdPill(label: 'Add', icon: TdIcons.plus, size: PillSize.action),
      )).height,
      31,
    );
    expect(
      (await measure(
        const TdPill(
          label: 'Retry',
          tone: PillTone.ink,
          size: PillSize.compact,
        ),
      )).height,
      28,
    );
    expect(
      (await measure(
        const TdPill(
          label: 'Required',
          tone: PillTone.well,
          size: PillSize.status,
          dotColor: Color(0xFF5A7A0C),
        ),
      )).height,
      19,
    );
    expect(
      (await measure(
        const TdPill(
          label: 'Helping',
          icon: TdIcons.arrowUpRight,
          size: PillSize.hero,
        ),
      )).height,
      32,
    );
  });

  testWidgets('TdPill status draws its 6 px dot', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          const Center(
            child: TdPill(
              label: 'Required',
              tone: PillTone.well,
              size: PillSize.status,
              dotColor: Color(0xFF5A7A0C),
            ),
          ),
        ),
      ),
    );

    final dot = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints?.maxWidth == 6 &&
          widget.constraints?.maxHeight == 6,
    );
    expect(dot, findsOneWidget);
  });

  testWidgets('fillColor overrides the tone fill', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: TdPill(
              label: 'Route only',
              tone: PillTone.well,
              fillColor: TdColors.lightOn.card,
            ),
          ),
        ),
      ),
    );

    final box = tester.widget<Container>(
      find
          .descendant(of: find.byType(TdPill), matching: find.byType(Container))
          .first,
    );
    expect((box.decoration! as BoxDecoration).color, TdColors.lightOn.card);
  });

  testWidgets('borderColor outlines the pill and drops the tone fill', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: TdPill(
              label: 'No reading',
              size: PillSize.hero,
              fillColor: Colors.transparent,
              labelColor: TdColors.lightOn.mut,
              borderColor: TdColors.lightOn.df,
            ),
          ),
        ),
      ),
    );

    final box = tester.widget<Container>(
      find
          .descendant(of: find.byType(TdPill), matching: find.byType(Container))
          .first,
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, Colors.transparent);
    expect((decoration.border! as Border).top.color, TdColors.lightOn.df);
  });

  testWidgets('TdPill tap calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdPill(label: 'Push', onTap: () => taps++),
        ),
      ),
    );
    await tester.tap(find.byType(TdPill));
    expect(taps, 1);
  });
}
