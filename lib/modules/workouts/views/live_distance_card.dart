// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

/// The distance so far, dimmed while it is an estimate from steps.
class LiveDistanceCard extends StatelessWidget {
  const LiveDistanceCard({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final approximate = controller.distanceApproximate;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            LiveDistanceCopy.distanceCaption,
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
    );
  }
}
