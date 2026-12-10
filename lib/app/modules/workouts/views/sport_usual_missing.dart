// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The usual card when the activities failed to load.
class SportUsualMissing extends StatelessWidget {
  const SportUsualMissing({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
            child: Text(
              SportChooserCopy.usual,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              _Dashed(
                width: 52,
                height: 52,
                radius: TdSize.r17,
                color: colors.df,
              ),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [
                      _Dashed(
                        width: 150,
                        height: 22,
                        radius: TdSize.rSm,
                        color: colors.df,
                      ),
                      _Dashed(
                        width: 100,
                        height: 10,
                        radius: TdSize.rPill,
                        color: colors.df,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed({
    required this.width,
    required this.height,
    required this.radius,
    required this.color,
  });

  final double width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DottedBorder(
      options: RoundedRectDottedBorderOptions(
        radius: Radius.circular(radius),
        strokeWidth: 1.5,
        color: color,
        dashPattern: const [5, 3],
        padding: EdgeInsets.zero,
      ),
      child: SizedBox(width: width, height: height),
    );
  }
}
