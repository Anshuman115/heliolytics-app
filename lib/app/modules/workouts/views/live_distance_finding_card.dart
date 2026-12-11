// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The finding-GPS card: no signal yet, a low strip and the steps offer.
class LiveDistanceFindingCard extends StatelessWidget {
  const LiveDistanceFindingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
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
            children: [
              Text(
                LiveDistanceCopy.findingTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const TdPill(
                label: LiveDistanceCopy.useSteps,
                tone: PillTone.well,
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = 0; index < 8; index++)
                const TdDot(kind: DotKind.low),
            ],
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              Icon(TdIcons.smartphone, size: 16, color: colors.acx),
              Text(
                LiveDistanceCopy.phoneNearOpenSky,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
