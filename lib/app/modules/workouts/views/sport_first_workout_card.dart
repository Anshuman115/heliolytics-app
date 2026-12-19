// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The first workout card: a title and Run, Walk and Strength.
class SportFirstWorkoutCard extends StatelessWidget {
  const SportFirstWorkoutCard({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Text(
            SportChooserCopy.firstWorkout,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Text(
            SportChooserCopy.pickSport,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsDisplayXs,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 40 / TdSize.fsDisplayXs,
            ),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (final sport in controller.firstWorkoutSports)
                Expanded(
                  child: _Starter(sport: sport, controller: controller),
                ),
            ],
          ),
          Text(
            SportChooserCopy.usualLandsHere,
            style: TextStyle(
              fontFamily: TdFont.fontHand,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwSemibold,
              color: colors.acx,
              height: 30 / TdSize.fsHand,
            ),
          ),
        ],
      ),
    );
  }
}

class _Starter extends StatelessWidget {
  const _Starter({required this.sport, required this.controller});

  final Sport sport;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.select(sport),
      child: Container(
        height: 84,
        padding: const EdgeInsets.all(TdSize.sp12),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp8,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.r11),
              ),
              child: Icon(
                sportIconFor(title: sport.name, sportId: sport.id),
                size: 16,
                color: colors.acx,
              ),
            ),
            Text(
              sport.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
