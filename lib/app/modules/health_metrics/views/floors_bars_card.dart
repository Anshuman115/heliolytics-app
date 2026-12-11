// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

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
          Row(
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
                          borderRadius: BorderRadius.circular(TdSize.rBar),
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
          _progress(context),
          _pace(context),
        ],
      ),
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
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
