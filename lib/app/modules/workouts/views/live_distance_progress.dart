// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The kilometres card: how far of the goal, with one dot per kilometre.
class LiveDistanceProgress extends StatelessWidget {
  const LiveDistanceProgress({super.key, required this.controller});

  final LiveDistanceController controller;

  static const int _maxDots = 12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final approximate = controller.distanceApproximate;
    final done = controller.kmDone;
    final goal = controller.kmGoal;
    final dots = goal.clamp(0, _maxDots);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                LiveDistanceCopy.kmCaptionText(done, goal),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                LiveDistanceCopy.distanceText(
                  controller.distanceM,
                  approximate: approximate,
                ),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: approximate ? colors.dim : colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = 0; index < dots; index++)
                TdDot(
                  kind: index < done
                      ? DotKind.good
                      : (index == done ? DotKind.pending : DotKind.empty),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
