// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_dot_digits.dart';

import '../support/component_harness.dart';

int _litDots(List<int> rows) {
  var count = 0;
  for (final mask in rows) {
    for (var bit = 0; bit < 3; bit++) {
      if (mask & (1 << bit) != 0) count++;
    }
  }
  return count;
}

void main() {
  test('every digit is a 3 x 5 grid with the lit dots OpenPencil draws', () {
    expect(TdDotDigits.glyphs, hasLength(10));
    for (final rows in TdDotDigits.glyphs) {
      expect(rows, hasLength(5));
      for (final mask in rows) {
        expect(mask, inInclusiveRange(0, 0x7));
      }
    }

    expect(
      [for (final rows in TdDotDigits.glyphs) _litDots(rows)],
      [12, 8, 11, 11, 9, 11, 12, 7, 13, 12],
    );
  });

  test('two digits take two widths and one gap', () {
    expect(TdDotDigits.gapFor(9), 4.5);
    expect(TdDotDigits.digitGapFor(9), closeTo(13, 1e-9));
    expect(TdDotDigits.digitWidthFor(9), closeTo(36, 1e-9));
    expect(TdDotDigits.sizeFor('78', 9).width, closeTo(85, 1e-9));
    expect(TdDotDigits.sizeFor('78', 9).height, closeTo(63, 1e-9));
    expect(
      TdDotDigits.sizeFor('78', 9).width,
      closeTo(
        2 * TdDotDigits.digitWidthFor(9) + TdDotDigits.digitGapFor(9),
        1e-9,
      ),
    );
  });

  test('separator cells sit tight to their digits', () {
    // 14.7 is four cells with one gap: the decimal cell abuts both digits.
    expect(TdDotDigits.sizeFor('14.7', 9).width, closeTo(157, 1e-9));
    // 22:45 is five cells with a gap between each pair of digits only.
    expect(TdDotDigits.sizeFor('22:45', 9).width, closeTo(206, 1e-9));
  });

  test('a thousands comma adds one more gap instead of a dot', () {
    expect(
      TdDotDigits.sizeFor('7,480', 9).width -
          TdDotDigits.sizeFor('7480', 9).width,
      closeTo(TdDotDigits.digitGapFor(9), 1e-9),
    );
    expect(TdDotDigits.sizeFor('7,480', 9).width, closeTo(196, 1e-9));
  });

  test('characters other than digits and separators are skipped', () {
    expect(TdDotDigits.sizeFor('7-8', 9), TdDotDigits.sizeFor('78', 9));
    expect(TdDotDigits.sizeFor('', 9), Size.zero);
  });

  testWidgets('draws at the size the digits take', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: TdDotDigits(
              digits: '78',
              dotSize: 9,
              color: TdColors.lightOn.ink,
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdDotDigits)).width, closeTo(85, 1e-9));
    expect(tester.getSize(find.byType(TdDotDigits)).height, closeTo(63, 1e-9));
  });
}
