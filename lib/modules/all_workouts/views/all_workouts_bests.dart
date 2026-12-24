// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The all-time bests as one sideways row of tiles, so the card stays short
/// enough to leave the list in view. Draws nothing without bests.
class AllWorkoutsBests extends StatelessWidget {
  const AllWorkoutsBests({super.key, required this.controller});

  final AllWorkoutsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.bests.isEmpty) return const SizedBox.shrink();
      final colors = context.td;
      return TdCard(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp8,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: TdSize.sp18),
              child: Text(
                AllWorkoutsCopy.bests,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: TdSize.sp18),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp8,
                  children: [
                    for (final best in controller.bests)
                      _BestTile(
                        name: AllWorkoutsCopy.bestName(best.kind),
                        value: AllWorkoutsCopy.bestValue(best),
                        exercise: best.label,
                        day: AllWorkoutsCopy.bestDay(
                          best.dayKey,
                          todayKey: controller.todayKey,
                        ),
                        onTap: () => _open(best),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  void _open(PersonalBest best) {
    final id = best.activityId;
    Get.toNamed<void>(
      id == null ? Routes.day(best.dayKey) : Routes.workoutSummary(id),
    );
  }
}

class _BestTile extends StatelessWidget {
  const _BestTile({
    required this.name,
    required this.value,
    required this.exercise,
    required this.day,
    required this.onTap,
  });

  final String name;
  final String value;
  final String? exercise;
  final String day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final caption = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      color: colors.mut,
      height: 14 / TdSize.fsCaption,
    );
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 108, maxWidth: 216),
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp1,
          children: [
            Text(name, style: caption),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 19 / TdSize.fsTitle,
              ),
            ),
            if (exercise case final exercise?) Text(exercise, style: caption),
            Text(day, style: caption),
          ],
        ),
      ),
    );
  }
}
