// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_parts.dart';

/// The loading frame: the header and five card skeletons.
class WorkoutSummaryLoading extends StatelessWidget {
  const WorkoutSummaryLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp12,
          children: [
            WorkoutSkeletonBar(width: 46, height: 46),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp6,
              children: [
                WorkoutSkeletonBar(width: 150, height: 14),
                WorkoutSkeletonBar(width: 110, height: 10),
              ],
            ),
          ],
        ),
        _SkeletonCard(captionWidth: 64, barWidth: 140, barHeight: 52),
        _SkeletonCard(captionWidth: 90, barWidth: 292, barHeight: 56),
        _SkeletonCard(captionWidth: 76, barWidth: 292, barHeight: 70),
        _SkeletonCard(captionWidth: 70, barWidth: 292, barHeight: 60),
        _SkeletonCard(captionWidth: 80, barWidth: 292, barHeight: 90),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({
    required this.captionWidth,
    required this.barWidth,
    required this.barHeight,
  });

  final double captionWidth;
  final double barWidth;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    return WorkoutCard(
      gap: TdSize.sp10,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp14,
      ),
      children: [
        WorkoutSkeletonBar(width: captionWidth, height: 10),
        WorkoutSkeletonBar(width: barWidth, height: barHeight),
      ],
    );
  }
}

/// The failed frame: the error card, the ghost card and the server's line.
class WorkoutSummaryFailed extends StatelessWidget {
  const WorkoutSummaryFailed({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Container(
          padding: const EdgeInsets.all(TdSize.sp20),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                  child: Icon(
                    TdIcons.cloudOff,
                    size: TdSize.sp22,
                    color: colors.onac,
                  ),
                ),
              ),
              Text(
                WorkoutSummaryCopy.failedTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwSemibold,
                  color: colors.ink,
                  height: 30 / TdSize.fsHand,
                ),
              ),
              Text(
                WorkoutSummaryCopy.failedBody,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              TdButton(
                label: WorkoutSummaryCopy.tryAgain,
                icon: TdIcons.refreshCw,
                onPressed: controller.load,
              ),
            ],
          ),
        ),
        const WorkoutCard(
          gap: TdSize.sp10,
          padding: EdgeInsets.symmetric(
            horizontal: TdSize.sp18,
            vertical: TdSize.sp16,
          ),
          children: [
            WorkoutSkeletonBar(width: 76, height: 10),
            WorkoutSkeletonBar(width: 210, height: 22),
            WorkoutSkeletonBar(width: 130, height: 10),
          ],
        ),
        const TdHandNote(WorkoutSummaryCopy.failedNote),
      ],
    );
  }
}
