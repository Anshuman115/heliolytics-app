// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/week_total_card.dart';

/// The selected day's active minutes by hour: twenty four stacked bars, the
/// hour axis and the three figures under them.
class ActiveMinutesDayCard extends StatelessWidget {
  const ActiveMinutesDayCard({super.key, required this.controller});

  final ActiveMinutesController controller;

  static const double _barArea = WeekTotalCard.barArea;
  static const int _hours = 24;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            height: TdSize.sp15,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  HealthMetricsCopy.byTheHour,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: 1,
                  ),
                ),
                WeekLegend(
                  keys: [
                    (label: HealthMetricsCopy.briskPart, color: td.df),
                    (label: HealthMetricsCopy.hardTwiceLabel, color: td.dg),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            height: _barArea,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp3,
              children: [
                for (var hour = 0; hour < _hours; hour++)
                  Expanded(child: _bar(td, _hourAt(hour))),
              ],
            ),
          ),
          SizedBox(
            height: TdSize.sp13,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in HealthMetricsCopy.axisHours)
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 50,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                _figure(
                  context,
                  label: HealthMetricsCopy.briskFigure,
                  minutes: controller.moderate ?? 0,
                ),
                _figure(
                  context,
                  label: HealthMetricsCopy.hardFigure,
                  minutes: controller.vigorous ?? 0,
                ),
                _figure(
                  context,
                  label: HealthMetricsCopy.fromHrFigure,
                  minutes: controller.fromHrMin ?? 0,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ActiveMinutesHour? _hourAt(int hour) {
    for (final entry in controller.hourly) {
      if (entry.hour == hour) return entry;
    }
    return null;
  }

  Widget _bar(TdColors td, ActiveMinutesHour? hour) {
    if (hour == null) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          height: TdSize.sp3,
          decoration: BoxDecoration(
            color: td.line,
            borderRadius: BorderRadius.circular(TdSize.rBar),
          ),
        ),
      );
    }
    final moderate = controller.hourlyModerateFraction(hour) * _barArea;
    final vigorous = controller.hourlyVigorousFraction(hour) * _barArea;
    if (moderate == 0 && vigorous == 0) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          height: TdSize.sp3,
          decoration: BoxDecoration(
            color: td.line,
            borderRadius: BorderRadius.circular(TdSize.rBar),
          ),
        ),
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vigorous > 0)
          Container(
            height: vigorous,
            decoration: BoxDecoration(
              color: td.dg,
              borderRadius: BorderRadius.circular(TdSize.r5),
            ),
          ),
        if (vigorous > 0 && moderate > 0) const SizedBox(height: TdSize.sp2),
        if (moderate > 0)
          Container(
            height: moderate,
            decoration: BoxDecoration(
              color: td.df,
              borderRadius: BorderRadius.circular(TdSize.r5),
            ),
          ),
      ],
    );
  }

  Widget _figure(
    BuildContext context, {
    required String label,
    required int minutes,
  }) {
    final td = context.td;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp1,
          children: [
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                height: TdSize.sp13 / TdSize.fsXs,
                color: td.mut,
              ),
            ),
            Text(
              HealthMetricsCopy.minutesValue(minutes),
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                height: TdSize.sp20 / TdSize.fsTitleSm,
                color: td.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
