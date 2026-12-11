// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The stop gesture bar: the ink track filling with accent as the hold runs.
class LiveDistanceHoldBar extends StatelessWidget {
  const LiveDistanceHoldBar({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final progress = controller.holdProgress.value.clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp10,
      children: [
        Text(
          LiveDistanceCopy.letGo,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwMedium,
            color: colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(TdSize.r24),
          child: SizedBox(
            height: 76,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: colors.ink)),
                  SizedBox(
                    width: constraints.maxWidth * progress,
                    height: 76,
                    child: ColoredBox(color: colors.ac),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TdSize.sp24,
                      ),
                      child: Row(
                        spacing: TdSize.sp12,
                        children: [
                          Icon(TdIcons.square, size: 22, color: colors.onac),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  LiveDistanceCopy.endingRun,
                                  style: TextStyle(
                                    fontFamily: TdFont.fontSans,
                                    fontSize: TdSize.fsTitleSm,
                                    fontWeight: TdWeight.fwBold,
                                    color: colors.onac,
                                    height: 20 / TdSize.fsTitleSm,
                                  ),
                                ),
                                Text(
                                  LiveDistanceCopy.holdOneSecond,
                                  style: TextStyle(
                                    fontFamily: TdFont.fontSans,
                                    fontSize: TdSize.fsSm,
                                    fontWeight: TdWeight.fwRegular,
                                    color: colors.onac,
                                    height: 15 / TdSize.fsSm,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsTitleSm,
                              fontWeight: TdWeight.fwBold,
                              color: colors.bg,
                              height: 20 / TdSize.fsTitleSm,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
