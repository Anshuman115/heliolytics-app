// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The count dots under a goal number, with a dash between dots when OpenPencil
/// draws the rests.
class ReadyCountDots extends StatelessWidget {
  const ReadyCountDots({
    super.key,
    required this.count,
    this.dotSize = 20,
    this.gap = TdSize.sp6,
    this.dashWidth = 22,
    this.showDashes = true,
  });

  final int count;
  final double dotSize;
  final double gap;
  final double dashWidth;
  final bool showDashes;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: gap,
      children: [
        for (var index = 0; index < count; index++) ...[
          if (showDashes && index > 0)
            Container(
              width: dashWidth,
              height: 4,
              decoration: BoxDecoration(
                color: colors.df,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(color: colors.dg, shape: BoxShape.circle),
          ),
        ],
      ],
    );
  }
}
