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
    'tone-well-icon-no': () =>
        const SizedBox(width: 53, child: TdPill(label: 'Push', tone: PillTone.well)),
    'tone-well-icon-yes': () => const SizedBox(
      width: 71,
      child: TdPill(label: 'Push', icon: TdIcons.check, tone: PillTone.well),
    ),
    'tone-ink-icon-no': () =>
        const SizedBox(width: 53, child: TdPill(label: 'Push', tone: PillTone.ink)),
    'tone-ink-icon-yes': () => const SizedBox(
      width: 71,
      child: TdPill(label: 'Push', icon: TdIcons.check, tone: PillTone.ink),
    ),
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
