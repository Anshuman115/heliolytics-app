// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The sans style the What shaped the score screen draws its text with.
TextStyle scoreSans({
  required double size,
  required Color color,
  FontWeight weight = TdWeight.fwRegular,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// The small caps heading OpenPencil puts on top of a card.
TextStyle scoreCaption(BuildContext context) => scoreSans(
  size: TdSize.fsCaption,
  weight: TdWeight.fwMedium,
  color: context.td.mut,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

/// The four-dot rating scale: filled dots in `dg`, empty dots in `well`.
class ScoreRatingDots extends StatelessWidget {
  const ScoreRatingDots({super.key, required this.filled});

  final int filled;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp4,
      children: [
        for (var index = 0; index < 4; index++)
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: index < filled ? td.dg : td.well,
            ),
          ),
      ],
    );
  }
}
