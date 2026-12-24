// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';

/// The spacing the dots take, as shares of one dot's diameter: [gapRatio] is
/// the gap inside a digit and [digitGapRatio] the gap between two cells.
class TdDotSpacing {
  const TdDotSpacing({required this.gapRatio, required this.digitGapRatio});

  final double gapRatio;
  final double digitGapRatio;

  /// The spacing the approved Dots number frames draw: half a dot inside a
  /// digit, 13/9 of a dot between digits.
  static const TdDotSpacing display = TdDotSpacing(
    gapRatio: 0.5,
    digitGapRatio: 13 / 9,
  );

  /// The tighter spacing the Appearance preview draws.
  static const TdDotSpacing preview = TdDotSpacing(
    gapRatio: 4 / 9,
    digitGapRatio: 10 / 9,
  );
}

/// A big number drawn as dots, one 3 x 5 grid per digit.
///
/// The dots, their spacing and the unlit dots come from OpenPencil's Dots
/// number frames: a lit dot is the colour the caller passes, an unlit dot is
/// the theme's line colour. A full stop draws one dot in the middle column's
/// bottom row, a colon dots in rows 2 and 4, a range's en dash lights the
/// middle row of its own cell, and a thousands comma adds the two-pitch gap
/// with no dot. Other characters are skipped.
class TdDotDigits extends StatelessWidget {
  const TdDotDigits({
    super.key,
    required this.digits,
    required this.dotSize,
    required this.color,
    this.spacing = TdDotSpacing.display,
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

  static const List<int> _dash = [0x0, 0x0, 0x7, 0x0, 0x0];

  /// The digit string; digits and the `,` `.` `:` and `–` separators are drawn.
  final String digits;

  /// One dot's diameter. The gaps follow its ratio.
  final double dotSize;

  /// The lit dot colour.
  final Color color;

  /// The gap ratios inside and between digits.
  final TdDotSpacing spacing;

  static double gapFor(
    double dotSize, {
    TdDotSpacing spacing = TdDotSpacing.display,
  }) => dotSize * spacing.gapRatio;

  static double digitGapFor(
    double dotSize, {
    TdDotSpacing spacing = TdDotSpacing.display,
  }) => dotSize * spacing.digitGapRatio;

  static double digitWidthFor(
    double dotSize, {
    TdDotSpacing spacing = TdDotSpacing.display,
  }) => 3 * dotSize + 2 * gapFor(dotSize, spacing: spacing);

  /// The size the drawn cells take: each digit or separator cell's width plus
  /// the gaps between them, where a separator cell sits tight to its
  /// neighbours and a thousands comma adds one more gap.
  static Size sizeFor(
    String digits,
    double dotSize, {
    TdDotSpacing spacing = TdDotSpacing.display,
  }) {
    final tokens = _tokens(digits);
    if (tokens.isEmpty) return Size.zero;
    final width = _widthFor(tokens, dotSize, spacing);
    final height = 5 * dotSize + 4 * gapFor(dotSize, spacing: spacing);
    return Size(width, height);
  }

  static List<_DotToken> _tokens(String value) => [
    for (final rune in value.runes)
      switch (rune) {
        0x30 ||
        0x31 ||
        0x32 ||
        0x33 ||
        0x34 ||
        0x35 ||
        0x36 ||
        0x37 ||
        0x38 ||
        0x39 => _DotToken.digit(rune - 0x30),
        0x2c => const _DotToken.grouping(),
        0x2e => const _DotToken.point(),
        0x3a => const _DotToken.colon(),
        0x2013 => const _DotToken.dash(),
        _ => null,
      },
  ].whereType<_DotToken>().toList();

  static double _widthFor(
    List<_DotToken> tokens,
    double dotSize,
    TdDotSpacing spacing,
  ) {
    final cell = digitWidthFor(dotSize, spacing: spacing);
    final gap = digitGapFor(dotSize, spacing: spacing);
    var width = 0.0;
    var placed = 0;
    _DotTokenKind? previous;
    for (final token in tokens) {
      if (token.kind == _DotTokenKind.grouping) {
        if (placed > 0) width += gap;
        continue;
      }
      if (placed > 0 && !_attaches(token.kind) && !_attaches(previous!)) {
        width += gap;
      }
      width += cell;
      placed++;
      previous = token.kind;
    }
    return width;
  }

  static bool _attaches(_DotTokenKind kind) =>
      kind == _DotTokenKind.point || kind == _DotTokenKind.colon;

  @override
  Widget build(BuildContext context) {
    final tokens = _tokens(digits);
    final size = sizeFor(digits, dotSize, spacing: spacing);
    return CustomPaint(
      size: size,
      painter: _DotDigitsPainter(
        digits: digits,
        tokens: tokens,
        dotSize: dotSize,
        spacing: spacing,
        color: color,
        unlitColor: context.td.line,
      ),
    );
  }
}

enum _DotTokenKind { digit, dash, point, colon, grouping }

class _DotToken {
  const _DotToken.digit(this.digit) : kind = _DotTokenKind.digit;

  const _DotToken.dash() : kind = _DotTokenKind.dash, digit = null;

  const _DotToken.point() : kind = _DotTokenKind.point, digit = null;

  const _DotToken.colon() : kind = _DotTokenKind.colon, digit = null;

  const _DotToken.grouping() : kind = _DotTokenKind.grouping, digit = null;

  final _DotTokenKind kind;
  final int? digit;
}

class _DotDigitsPainter extends CustomPainter {
  const _DotDigitsPainter({
    required this.digits,
    required this.tokens,
    required this.dotSize,
    required this.spacing,
    required this.color,
    required this.unlitColor,
  });

  /// The drawn string; [tokens] is rebuilt each build, so this is what the
  /// repaint check compares.
  final String digits;
  final List<_DotToken> tokens;
  final double dotSize;
  final TdDotSpacing spacing;
  final Color color;
  final Color unlitColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = TdDotDigits.gapFor(dotSize, spacing: spacing);
    final digitGap = TdDotDigits.digitGapFor(dotSize, spacing: spacing);
    final cell = TdDotDigits.digitWidthFor(dotSize, spacing: spacing);
    final lit = Paint()..color = color;
    final unlit = Paint()..color = unlitColor;
    final radius = dotSize / 2;
    final middleX = dotSize + gap + radius;

    var x = 0.0;
    var placed = 0;
    _DotTokenKind? previous;
    for (final token in tokens) {
      if (token.kind == _DotTokenKind.grouping) {
        if (placed > 0) x += digitGap;
        continue;
      }
      if (placed > 0 && !_attaches(token.kind) && !_attaches(previous!)) {
        x += digitGap;
      }
      switch (token.kind) {
        case _DotTokenKind.digit || _DotTokenKind.dash:
          final rows = token.kind == _DotTokenKind.dash
              ? TdDotDigits._dash
              : TdDotDigits.glyphs[token.digit!];
          for (var row = 0; row < rows.length; row++) {
            final mask = rows[row];
            for (var column = 0; column < 3; column++) {
              final on = mask & (1 << (2 - column)) != 0;
              final center = Offset(
                x + column * (dotSize + gap) + radius,
                row * (dotSize + gap) + radius,
              );
              canvas.drawCircle(center, radius, on ? lit : unlit);
            }
          }
        case _DotTokenKind.point:
          canvas.drawCircle(
            Offset(x + middleX, 4 * (dotSize + gap) + radius),
            radius,
            lit,
          );
        case _DotTokenKind.colon:
          for (final row in const [1, 3]) {
            canvas.drawCircle(
              Offset(x + middleX, row * (dotSize + gap) + radius),
              radius,
              lit,
            );
          }
        case _DotTokenKind.grouping:
          break;
      }
      x += cell;
      placed++;
      previous = token.kind;
    }
  }

  static bool _attaches(_DotTokenKind kind) =>
      kind == _DotTokenKind.point || kind == _DotTokenKind.colon;

  @override
  bool shouldRepaint(_DotDigitsPainter oldDelegate) =>
      oldDelegate.digits != digits ||
      oldDelegate.dotSize != dotSize ||
      oldDelegate.spacing != spacing ||
      oldDelegate.color != color ||
      oldDelegate.unlitColor != unlitColor;
}
