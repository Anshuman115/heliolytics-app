// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/week_total_card.dart';

/// The week's heart points by day: the seven bars on OpenPencil's fixed scale, the
/// weekday letters, the aim track and the day that drops off tomorrow.
class HeartPointsWeekCard extends StatelessWidget {
  const HeartPointsWeekCard({super.key, required this.controller, this.onTap});

  final HeartPointsController controller;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final dropOffWeekday = controller.dropOffWeekday;
    final dropOffPoints = controller.dropOffDay?.points ?? 0;
    final total = controller.total7 ?? 0;
    return WeekTotalCard(
      onTap: onTap,
      barColumns: [
        for (final bar in controller.bars7)
          if (bar.points == 0)
            WeekEmptyBar(color: td.df)
          else
            WeekBar(
              height: bar.fraction * WeekTotalCard.barArea,
              color: bar.isSelectedDay ? td.ac : td.df,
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
      headTrailing: Text(
        HealthMetricsCopy.aimLabel(controller.aim),
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: td.ink,
        ),
      ),
      footerLeft: HealthMetricsCopy.of(total, controller.aim),
      footerRight: dropOffWeekday == null
          ? null
          : HealthMetricsCopy.dropOff(dropOffWeekday, dropOffPoints),
    );
  }
}
