// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

/// The day's steps by hour, the goal bar with the usual-by-now tick, and the
/// line saying when the goal was met.
class StepsBarsCard extends StatelessWidget {
  const StepsBarsCard({super.key, required this.controller});

  final StepsController controller;

  static const double _barArea = StepsController.chartHeight;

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
          if (controller.stepsAboveGoal case final above?)
            Text(
              HealthMetricsCopy.stepsAboveGoal(above),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                color: td.mut,
              ),
            ),
        ],
      ),
    );
  }

  /// The hours up to the last recorded one: a later hour has no count yet.
  String _spoken() => hourlyBarsSummary(
    metric: HealthMetricsCopy.stepsLabel,
    unit: 'steps',
    asOf: controller.asOfClock,
    hours: controller.hourly.take((controller.currentHour ?? 23) + 1),
    format: formatStepCount,
  );

  Color _barColor(TdColors td, StepsBarTone tone) => switch (tone) {
    StepsBarTone.past => td.df,
    StepsBarTone.peak => td.dg,
    StepsBarTone.current => td.ac,
    StepsBarTone.future => td.line,
  };

  Widget _progress(BuildContext context) {
    final td = context.td;
    final usual = controller.usualFraction;
    final met = controller.goalMetAt != null;
    return SizedBox(
      height: 22,
      child: Stack(
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
          ),
          FractionallySizedBox(
            widthFactor: controller.fillFraction,
            alignment: Alignment.centerLeft,
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rXs),
              ),
            ),
          ),
          if (!met && usual != null)
            FractionallySizedBox(
              widthFactor: usual,
              alignment: Alignment.centerLeft,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  width: 2,
                  height: 20,
                  decoration: BoxDecoration(
                    color: td.ink,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pace(BuildContext context) {
    final td = context.td;
    final percent = controller.percentOfGoal;
    final metClock = controller.goalMetClock;
    final usual = controller.usualByNow;
    final toGo = controller.lastStepsToGoal;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp15),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: TdSize.sp8,
        children: [
          if (metClock != null)
            Text(
              HealthMetricsCopy.metAtLabel(metClock),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            )
          else if (usual != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp6,
              children: [
                Container(
                  width: 2,
                  height: 12,
                  decoration: BoxDecoration(
                    color: td.ink,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
                Text(
                  controller.canGoNext
                      ? HealthMetricsCopy.usualLabel(usual)
                      : HealthMetricsCopy.usualByNowLabel(usual),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          if (percent != null)
            Text(
              toGo == null
                  ? HealthMetricsCopy.percentOfGoal(percent)
                  : HealthMetricsCopy.stepsToGo(toGo),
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
