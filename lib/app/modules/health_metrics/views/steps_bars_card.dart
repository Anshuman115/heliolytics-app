// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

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

  Color _barColor(TdColors td, StepsBarTone tone) => switch (tone) {
    StepsBarTone.past => td.df,
    StepsBarTone.peak => td.dg,
    StepsBarTone.current => td.ac,
    StepsBarTone.future => td.line,
  };

  Widget _progress(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 22,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final usual = controller.usualFraction;
          final met = controller.goalMetAt != null;
          return Stack(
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
              Container(
                width: width * controller.fillFraction,
                height: 8,
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rXs),
                ),
              ),
              if (!met && usual != null)
                Positioned(
                  left: (width * usual - 1).clamp(0, width - 2),
                  child: Container(
                    width: 2,
                    height: 20,
                    decoration: BoxDecoration(
                      color: td.ink,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _pace(BuildContext context) {
    final td = context.td;
    final percent = controller.percentOfGoal;
    final metClock = controller.goalMetClock;
    final usual = controller.usualByNow;
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  HealthMetricsCopy.usualByNowLabel(usual),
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
