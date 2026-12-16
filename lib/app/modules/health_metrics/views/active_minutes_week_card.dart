// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/week_total_card.dart';

/// The week's active minutes by day: moderate and vigorous segments on OpenPencil's
/// fixed scale, the weekday letters, the aim track and either the day the aim
/// was met or the note that hard minutes count twice.
class ActiveMinutesWeekCard extends StatelessWidget {
  const ActiveMinutesWeekCard({super.key, required this.controller});

  final ActiveMinutesController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final total = controller.total7 ?? 0;
    final metWeekday = controller.aimMetWeekday;
    return WeekTotalCard(
      barColumns: [
        for (final bar in controller.bars7)
          if (bar.weighted == 0)
            WeekEmptyBar(color: td.line)
          else
            _stackedBar(
              td,
              bar,
              moderateHeight:
                  (bar.moderate / ActiveMinutesController.barFullScale).clamp(
                    0.0,
                    1.0,
                  ) *
                  WeekTotalCard.barArea,
              vigorousHeight:
                  (2 * bar.vigorous / ActiveMinutesController.barFullScale)
                      .clamp(0.0, 1.0) *
                  WeekTotalCard.barArea,
            ),
      ],
      days: [
        for (final bar in controller.bars7)
          (
            letter: controller.dayLetter(bar.dayKey),
            selected: bar.isSelectedDay,
          ),
      ],
      fill: total / controller.aim,
      headTrailing: WeekLegend(
        keys: [
          (label: HealthMetricsCopy.moderatePart, color: td.df),
          (label: HealthMetricsCopy.vigorousTwiceLabel, color: td.dg),
        ],
      ),
      footerLeft: HealthMetricsCopy.of(total, controller.aim),
      footerRight: controller.aimMet
          ? (metWeekday == null ? null : HealthMetricsCopy.metOn(metWeekday))
          : HealthMetricsCopy.hardMinutesCountTwice,
    );
  }

  Widget _stackedBar(
    TdColors td,
    ActiveMinutesBar bar, {
    required double moderateHeight,
    required double vigorousHeight,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vigorousHeight > 0)
          Container(
            height: vigorousHeight,
            decoration: BoxDecoration(
              color: bar.isSelectedDay ? td.ac : td.dg,
              borderRadius: BorderRadius.circular(TdSize.r5),
            ),
          ),
        if (vigorousHeight > 0 && moderateHeight > 0)
          const SizedBox(height: TdSize.sp2),
        if (moderateHeight > 0)
          Container(
            height: moderateHeight,
            decoration: BoxDecoration(
              color: td.df,
              borderRadius: BorderRadius.circular(TdSize.r5),
            ),
          ),
      ],
    );
  }
}
