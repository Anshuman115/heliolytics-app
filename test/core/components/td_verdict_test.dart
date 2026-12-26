// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

void main() {
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('the word stays inside the chip at ${scale}x', (tester) async {
      await loadOpenPencilFonts();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: themed(
              TdMode.light,
              TdDayState.on,
              const Center(
                child: SizedBox(
                  width: 256,
                  child: Wrap(
                    children: [
                      TdVerdict(icon: TdIcons.arrowUpRight, label: 'Train'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final chip = tester.getRect(find.byType(TdVerdict));
      final word = tester.getRect(find.text('Train'));
      expect(chip.height, scale == 1 ? 64 : greaterThan(64));
      expect(chip.width, lessThanOrEqualTo(256));
      expect(word.right, lessThan(chip.right));
      // The letters fill the middle of the font's own line.
      final letters = word.deflate(word.height * 0.1);
      expect(letters.top, greaterThan(chip.top));
      expect(letters.bottom, lessThan(chip.bottom));
    });
  }

  componentGolden('td_verdict', {
    for (final size in VerdictSize.values)
      size.name: () => TdVerdict(
        icon: TdIcons.arrowUpRight,
        label: 'Push',
        size: size,
      ),
  });

  openPencilCaptureTests('verdict', {
    'size-large': () => const SizedBox(
      width: 157,
      child: TdVerdict(icon: TdIcons.arrowUpRight, label: 'Push'),
    ),
    'size-small': () => const SizedBox(
      width: 78,
      child: TdVerdict(
        icon: TdIcons.arrowUpRight,
        label: 'Push',
        size: VerdictSize.small,
      ),
    ),
  });
}
