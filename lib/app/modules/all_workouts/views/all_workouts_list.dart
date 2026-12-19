// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/app/modules/all_workouts/views/all_workouts_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The workout list: one caption per day, then its rows, newest first.
class AllWorkoutsList extends StatelessWidget {
  const AllWorkoutsList({super.key, required this.controller});

  final AllWorkoutsController controller;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp2,
        children: [
          for (final group in controller.dayGroups) ...[
            Text(
              AllWorkoutsCopy.dayCaption(group.dayKey),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwMedium,
                color: context.td.mut,
                height: 13 / TdSize.fsXs,
              ),
            ),
            for (final activity in group.rows) _WorkoutRow(activity: activity),
          ],
        ],
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.activity});

  final ActivityMetric activity;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final id = activity.id;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: id == null
          ? null
          : () => Get.toNamed<void>(Routes.workoutSummary(id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(
                sportIconFor(
                  title: activity.title,
                  sportId: activity.sportId,
                  sportType: activity.sportType,
                ),
                size: 19,
                color: colors.acx,
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Row(
                    spacing: TdSize.sp6,
                    children: [
                      Flexible(
                        child: Text(
                          activity.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsBodyLg,
                            fontWeight: TdWeight.fwBold,
                            color: colors.ink,
                            height: 19 / TdSize.fsBodyLg,
                          ),
                        ),
                      ),
                      if (activity.isAuto) const _AutoChip(),
                    ],
                  ),
                  Text(
                    AllWorkoutsCopy.spanText(activity),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp1,
              children: [
                Text(
                  AllWorkoutsCopy.durationText(activity.durationSec),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp2,
                  children: [
                    if (AllWorkoutsCopy.aboveUsual(activity.loadVsUsual))
                      Icon(TdIcons.arrowUp, size: 10, color: colors.acx),
                    Text(
                      AllWorkoutsCopy.loadText(activity.trainingLoad),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsXs,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 13 / TdSize.fsXs,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoChip extends StatelessWidget {
  const _AutoChip();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp1,
        horizontal: TdSize.sp7,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        AllWorkoutsCopy.auto,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: colors.ink,
          height: 15 / TdSize.fsSm,
        ),
      ),
    );
  }
}
