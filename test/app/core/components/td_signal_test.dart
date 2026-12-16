// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

Widget _signal(
  SignalTone tone,
  SignalSize size, {
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return Padding(
    padding: padding,
    child: SizedBox(
      width: 110,
      child: TdSignal(label: 'HRV', value: '52', tone: tone, size: size),
    ),
  );
}

void main() {
  componentGolden('td_signal', {
    for (final tone in SignalTone.values)
      for (final size in SignalSize.values)
        '${tone.name} ${size.name}': () => SizedBox(
          width: 110,
          child: TdSignal(
            label: 'HRV',
            value: tone == SignalTone.missing ? null : '52',
            tone: tone,
            size: size,
          ),
        ),
  });

  // The 1.5 px outline is centred on the edge, so OpenPencil's crop adds 0.75 px.
  const edge = EdgeInsets.all(0.75);
  openPencilCaptureTests('signal', {
    'tone-normal-size-regular': () =>
        _signal(SignalTone.normal, SignalSize.regular),
    'tone-accent-size-regular': () =>
        _signal(SignalTone.accent, SignalSize.regular),
    'tone-missing-size-regular': () => _signal(
      SignalTone.missing,
      SignalSize.regular,
      padding: edge,
    ),
    'tone-normal-size-compact': () =>
        _signal(SignalTone.normal, SignalSize.compact),
    'tone-accent-size-compact': () =>
        _signal(SignalTone.accent, SignalSize.compact),
    'tone-missing-size-compact': () => _signal(
      SignalTone.missing,
      SignalSize.compact,
      padding: edge,
    ),
  });

  testWidgets('TdSignal missing shows an em dash instead of the value', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          const SizedBox(
            width: 110,
            child: TdSignal(
              label: 'HRV',
              value: '52',
              tone: SignalTone.missing,
            ),
          ),
        ),
      ),
    );
    expect(find.text('\u2014'), findsOneWidget);
    expect(find.text('52'), findsNothing);
  });
}
