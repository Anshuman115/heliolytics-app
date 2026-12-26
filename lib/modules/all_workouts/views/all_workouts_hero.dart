// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_copy.dart';

/// The hero card: the caption, the 30-day count and the ten recent-day dots.
class AllWorkoutsHero extends StatelessWidget {
  const AllWorkoutsHero({super.key, required this.controller});

  final AllWorkoutsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final filter = controller.filter.value;
    final count = controller.count30;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Text(
            AllWorkoutsCopy.heroCaption(filter),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          SizedBox(
            height: 82,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp6,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsDisplaySm,
                    fontWeight: TdWeight.fwBold,
                    color: count == 0 ? colors.dim : colors.ink,
                    letterSpacing: -2,
                    height: 82 / TdSize.fsDisplaySm,
                  ),
                ),
                Text(
                  AllWorkoutsCopy.heroUnit(filter),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (final dot in controller.recentDots) TdDot(kind: dot),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The sport filter chips: All, Badminton, Run, Walk, Strength and Yoga.
class AllWorkoutsFilters extends StatelessWidget {
  const AllWorkoutsFilters({super.key, required this.controller});

  final AllWorkoutsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final selected = controller.filter.value;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: TdSize.sp6,
        children: [
          for (final option in AllWorkoutsFilter.values)
            TdPill(
              label: option.label,
              tone: option == selected ? PillTone.ink : PillTone.well,
              selected: option == selected,
              fillColor: option == selected ? null : colors.card,
              labelColor: option == selected ? colors.bg : colors.ink,
              onTap: () => unawaited(controller.selectFilter(option)),
            ),
        ],
      ),
    );
  }
}
