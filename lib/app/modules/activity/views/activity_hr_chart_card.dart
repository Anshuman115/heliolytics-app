// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/chart_bounds.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';

/// The workout's heart rate: the caption, the line over its baseline and the
/// three bpm labels under it.
class ActivityHrChartCard extends StatelessWidget {
  const ActivityHrChartCard({
    super.key,
    required this.samples,
    this.minText,
    this.avgText,
    this.maxText,
    this.emptyLabel,
    this.bounds,
  });

  final List<HeartRateSample> samples;
  final String? minText;
  final String? avgText;
  final String? maxText;

  /// The head's right-hand note, e.g. `NO SAMPLES`. OpenPencil leaves it empty on a
  /// workout with heart rate.
  final String? emptyLabel;

  /// The bpm axis, from the workout's min and max heart rate. Null scales the
  /// line to its own samples.
  final (double, double)? bounds;

  static const double _chartHeight = TdSize.sp40 + TdSize.sp40 + TdSize.sp12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ActivityCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            const Expanded(child: ActivityCaption('HEART RATE')),
            if (emptyLabel != null)
              Text(
                emptyLabel!,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  letterSpacing: 1,
                ),
              ),
          ],
        ),
        SizedBox(
          height: _chartHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: _Line(samples: samples, bounds: bounds),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(height: TdSize.sp1, color: colors.line),
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _Label('MIN', minText),
            _Label('AVG', avgText),
            _Label('MAX', maxText),
          ],
        ),
      ],
    );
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
        maxX: samples.isEmpty ? 1 : (samples.length - 1).toDouble(),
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

class _Label extends StatelessWidget {
  const _Label(this.caption, this.value);

  final String caption;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null) return const SizedBox.shrink();
    return Text(
      '$caption $value',
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: context.td.mut,
        letterSpacing: 0.4,
      ),
    );
  }
}
