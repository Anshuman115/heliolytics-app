// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_parts.dart';

/// The workout's heart rate: the line over its baseline and the min, average
/// and max under it. Absent when the workout has no heart rate at all.
class WorkoutHrCard extends StatelessWidget {
  const WorkoutHrCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  static const double _chartHeight = TdSize.sp40 * 2 + TdSize.sp12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final samples = controller.samples.toList();
      final labels = [
        (WorkoutSummaryCopy.chartMin, controller.minHr),
        (WorkoutSummaryCopy.chartAvg, controller.avgHr),
        (WorkoutSummaryCopy.chartMax, controller.maxHr),
      ];
      if (samples.isEmpty && labels.every((label) => label.$2 == null)) {
        return const SizedBox.shrink();
      }
      return WorkoutCard(
        gap: TdSize.sp6,
        children: [
          const WorkoutCardHead(caption: WorkoutSummaryCopy.heartRate),
          if (samples.isNotEmpty)
            Container(
              height: _chartHeight,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: colors.line)),
              ),
              child: _Line(samples: samples, bounds: controller.chartBounds),
            ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: TdSize.sp8,
            children: [
              for (final (caption, bpm) in labels)
                if (bpm != null)
                  WorkoutTinyCaps(WorkoutSummaryCopy.chartLabel(caption, bpm)),
            ],
          ),
        ],
      );
    });
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.samples, this.bounds});

  final List<HeartRateSample> samples;
  final (double, double)? bounds;

  @override
  Widget build(BuildContext context) {
    final (minY, maxY) =
        bounds ??
        chartYBounds([for (final sample in samples) sample.bpm.toDouble()]);
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (samples.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < samples.length; i++)
                FlSpot(i.toDouble(), samples[i].bpm.toDouble()),
            ],
            isCurved: false,
            color: context.td.acx,
            barWidth: TdSize.sp2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: false),
          ),
        ],
      ),
    );
  }
}
