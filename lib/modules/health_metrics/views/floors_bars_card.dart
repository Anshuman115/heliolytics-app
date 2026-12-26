// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

/// The day's floors by hour, the goal bar and the line saying how far the
/// total got against the goal.
class FloorsBarsCard extends StatelessWidget {
  const FloorsBarsCard({super.key, required this.controller});

  final FloorsController controller;

  static const double _barArea = FloorsController.chartHeight;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final goal = controller.goal;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp8,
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
              if (goal != null)
                Text(
                  HealthMetricsCopy.goalLabel(goal),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
            ],
          ),
          ChartSummary(
            label: _spoken(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                SizedBox(
                  height: _barArea,
                  child: Row(
                    spacing: TdSize.sp3,
                    children: [
                      for (final bar in controller.bars)
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: bar.height,
                              decoration: BoxDecoration(
                                color: _barColor(td, bar.tone),
                                borderRadius: BorderRadius.circular(
                                  TdSize.rBar,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final hour in HealthMetricsCopy.axisHours)
                      Text(
                        hour,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsXs,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.mut,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          _progress(context),
          _pace(context),
        ],
      ),
    );
  }

  /// The bars as drawn: an hour the server leaves out has no floors.
  String _spoken() {
    final floors = {for (final row in controller.hourly) row.hour: row.floors};
    return hourlyBarsSummary(
      metric: HealthMetricsCopy.floorsLabel,
      unit: HealthMetricsCopy.floorsUnit,
      asOf: controller.asOfClock,
      hours: [
        for (var hour = 0; hour <= (controller.currentHour ?? 23); hour++)
          floors[hour] ?? 0,
      ],
      format: HealthMetricsCopy.floorsCount,
    );
  }

  Color _barColor(TdColors td, FloorsBarTone tone) => switch (tone) {
    FloorsBarTone.past => td.df,
    FloorsBarTone.peak => td.dg,
    FloorsBarTone.current => td.ac,
  };

  Widget _progress(BuildContext context) {
    final td = context.td;
    final radius = BorderRadius.circular(TdSize.rXs);
    return SizedBox(
      height: 22,
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: 8,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(color: td.well, borderRadius: radius),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: controller.fillFraction,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: td.ac,
                      borderRadius: radius,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pace(BuildContext context) {
    final td = context.td;
    final total = controller.total;
    final goal = controller.goal;
    final percent = controller.percentOfGoal;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp15),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: TdSize.sp8,
        children: [
          if (total != null && goal != null)
            Text(
              HealthMetricsCopy.floorsOfGoal(total, goal),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          if (controller.goalMet)
            Text(
              HealthMetricsCopy.chipGoalMet,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            )
          else if (percent != null)
            Text(
              HealthMetricsCopy.percentOfGoal(percent),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
        ],
      ),
    );
  }
}
