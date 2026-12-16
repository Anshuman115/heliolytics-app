// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// One legend key: a marker and its word.
///
/// The marker is a [dotColor] circle of [dotSize], or [marker] when the key
/// is a shape of its own, such as a square or a day dot.
class TdLegend extends StatelessWidget {
  const TdLegend({
    super.key,
    required this.label,
    this.dotColor,
    this.marker,
    this.dotSize = TdSize.sp10,
    this.gap = TdSize.sp5,
    this.fontSize = TdSize.fsSm,
    this.lineHeight,
  }) : assert(
         (dotColor == null) != (marker == null),
         'Give a dotColor or a marker, not both',
       );

  final String label;
  final Color? dotColor;
  final Widget? marker;
  final double dotSize;
  final double gap;
  final double fontSize;

  /// The label's line height in logical pixels; null keeps the font's own.
  final double? lineHeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        marker ??
            Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: fontSize,
            fontWeight: TdWeight.fwRegular,
            color: context.td.mut,
            height: lineHeight == null ? null : lineHeight! / fontSize,
          ),
        ),
      ],
    );
  }
}
