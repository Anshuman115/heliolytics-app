// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';

/// A big number drawn as dots, one 3 x 5 grid per digit.
///
/// The dots, their spacing and the unlit dots come from OpenPencil's Appearance
/// preview: a lit dot is the colour the caller passes, an unlit dot is the
/// theme's line colour. Only the digits 0 to 9 are drawn; any other
/// character is skipped, because separators belong to a later ticket.
class TdDotDigits extends StatelessWidget {
  const TdDotDigits({
    super.key,
    required this.digits,
    required this.dotSize,
    required this.color,
  });

  /// The glyphs, one row bitmask per row, digits 0 to 9 in order.
  ///
  /// Bit 2 is the left dot, bit 0 the right dot.
  static const List<List<int>> glyphs = [
    [0x7, 0x5, 0x5, 0x5, 0x7],
    [0x2, 0x6, 0x2, 0x2, 0x7],
    [0x7, 0x1, 0x7, 0x4, 0x7],
    [0x7, 0x1, 0x7, 0x1, 0x7],
    [0x5, 0x5, 0x7, 0x1, 0x1],
    [0x7, 0x4, 0x7, 0x1, 0x7],
    [0x7, 0x4, 0x7, 0x5, 0x7],
    [0x7, 0x1, 0x2, 0x2, 0x2],
    [0x7, 0x5, 0x7, 0x5, 0x7],
    [0x7, 0x5, 0x7, 0x1, 0x7],
  ];

  /// The sizes the grid is drawn at: a 9 px dot leaves a 4 px gap inside a
  /// digit and a 10 px gap between digits, as OpenPencil draws them.
  static const double _gapRatio = 4 / 9;
  static const double _digitGapRatio = 10 / 9;

  /// The digit string; only 0 to 9 are drawn.
  final String digits;

  /// One dot's diameter. The gaps follow its ratio.
  final double dotSize;

  /// The lit dot colour.
  final Color color;

  static double gapFor(double dotSize) => dotSize * _gapRatio;

  static double digitGapFor(double dotSize) => dotSize * _digitGapRatio;

  static double digitWidthFor(double dotSize) =>
      3 * dotSize + 2 * gapFor(dotSize);

  /// The size the drawn digits take: each digit's width plus one gap
  /// between neighbours.
  static Size sizeFor(String digits, double dotSize) {
    final count = _drawnDigits(digits).length;
    if (count == 0) return Size.zero;
    final width =
        count * digitWidthFor(dotSize) + (count - 1) * digitGapFor(dotSize);
    final height = 5 * dotSize + 4 * gapFor(dotSize);
    return Size(width, height);
  }

  static List<int> _drawnDigits(String value) => [
    for (final rune in value.runes)
      if (rune >= 0x30 && rune <= 0x39) rune - 0x30,
  ];

  @override
  Widget build(BuildContext context) {
    final size = sizeFor(digits, dotSize);
    return CustomPaint(
      size: size,
      painter: _DotDigitsPainter(
        digits: _drawnDigits(digits),
        dotSize: dotSize,
        color: color,
        unlitColor: context.td.line,
      ),
    );
  }
}

class _DotDigitsPainter extends CustomPainter {
  const _DotDigitsPainter({
    required this.digits,
    required this.dotSize,
    required this.color,
    required this.unlitColor,
  });

  final List<int> digits;
  final double dotSize;
  final Color color;
  final Color unlitColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = TdDotDigits.gapFor(dotSize);
    final digitGap = TdDotDigits.digitGapFor(dotSize);
    final digitWidth = TdDotDigits.digitWidthFor(dotSize);
    final lit = Paint()..color = color;
    final unlit = Paint()..color = unlitColor;
    final radius = dotSize / 2;

    for (var index = 0; index < digits.length; index++) {
      final rows = TdDotDigits.glyphs[digits[index]];
      final originX = index * (digitWidth + digitGap);
      for (var row = 0; row < rows.length; row++) {
        final mask = rows[row];
        for (var column = 0; column < 3; column++) {
          final on = mask & (1 << (2 - column)) != 0;
          final center = Offset(
            originX + column * (dotSize + gap) + radius,
            row * (dotSize + gap) + radius,
          );
          canvas.drawCircle(center, radius, on ? lit : unlit);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DotDigitsPainter oldDelegate) =>
      oldDelegate.digits != digits ||
      oldDelegate.dotSize != dotSize ||
      oldDelegate.color != color ||
      oldDelegate.unlitColor != unlitColor;
}
