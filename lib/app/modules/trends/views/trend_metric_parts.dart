// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';

/// The hero at the top of a metric frame: a caption, an optional Today chip,
/// the display number and its fixed unit.
class TrendHero extends StatelessWidget {
  const TrendHero({
    super.key,
    required this.caption,
    required this.value,
    required this.unit,
    this.todayValue,
  });

  final String caption;
  final String value;
  final String unit;

  /// Draws the TODAY chip with this value when not null.
  final String? todayValue;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final today = todayValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp2,
      children: [
        SizedBox(
          height: today == null ? TdSize.sp14 : TdSize.sp24 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TrendCaption(caption),
              if (today != null)
                Container(
                  height: TdSize.sp24 + TdSize.sp1,
                  padding: const EdgeInsets.symmetric(
                    vertical: TdSize.sp5,
                    horizontal: TdSize.sp9,
                  ),
                  decoration: BoxDecoration(
                    color: td.ink,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Row(
                    spacing: TdSize.sp4,
                    children: [
                      Text(
                        'TODAY',
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsTiny,
                          fontWeight: TdWeight.fwRegular,
                          color: td.mut,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        today,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwBold,
                          color: td.card,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp5,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsDisplay,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    letterSpacing: -4,
                    height: 0.95,
                  ),
                ),
              ),
            ),
            Text(
              unit,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwSemibold,
                color: td.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One stat tile of a metric frame: a caption and a bold value.
class TrendStats extends StatelessWidget {
  const TrendStats({super.key, required this.tiles});

  final List<(String, String)> tiles;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (final (label, value) in tiles)
          Expanded(
            child: Container(
              height: TdSize.sp40 + TdSize.sp10,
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
                      color: td.mut,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The card that holds a metric's line, its caption and the period nav.
class TrendChartCard extends StatelessWidget {
  const TrendChartCard({
    super.key,
    required this.chart,
    required this.chartHeight,
    this.gap = TdSize.sp8,
    this.caption,
    this.periodLabel,
    this.bandLabel,
  });

  final Widget chart;
  final double chartHeight;
  final double gap;
  final String? caption;
  final String? periodLabel;
  final String? bandLabel;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final captionText = caption;
    final label = periodLabel;
    final band = bandLabel;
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
        spacing: gap,
        children: [
          SizedBox(height: chartHeight, child: chart),
          if (captionText != null)
            Text(
              captionText,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          if (label != null) TrendPeriodNav(label: label),
          if (band != null)
            Text(
              band,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
        ],
      ),
    );
  }
}

/// The two range arrows and the selected range label.
class TrendPeriodNav extends StatelessWidget {
  const TrendPeriodNav({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: TdSize.sp26,
          height: TdSize.sp26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: td.well,
            borderRadius: BorderRadius.circular(TdSize.rToggle),
          ),
          child: Icon(TdIcons.chevronLeft, size: TdSize.sp14, color: td.ink),
        ),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwSemibold,
              color: td.mut,
              letterSpacing: 1,
            ),
          ),
        ),
        Container(
          width: TdSize.sp26,
          height: TdSize.sp26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TdSize.rToggle),
          ),
          child: Icon(TdIcons.chevronRight, size: TdSize.sp14, color: td.dim),
        ),
      ],
    );
  }
}

/// A metric line with an optional usual band and the latest point marked.
///
/// Points are in x order. A jump larger than one x step starts a new segment,
/// so missing days and unmeasured minutes stay unconnected.
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.points,
    this.bandLow,
    this.bandHigh,
    this.minY,
    this.maxY,
  });

  final List<TrendChartPoint> points;
  final double? bandLow;
  final double? bandHigh;

  /// A fixed y domain, used when the Pen chart keeps headroom around the band.
  final double? minY;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final measured = [
      for (final point in points)
        if (point.value != null) point,
    ];
    if (measured.isEmpty) return const SizedBox.shrink();

    final values = [for (final point in measured) point.value!];
    final low = bandLow;
    final high = bandHigh;
    var lowY = values.reduce((a, b) => a < b ? a : b);
    var highY = values.reduce((a, b) => a > b ? a : b);
    if (low != null && low < lowY) lowY = low;
    if (high != null && high > highY) highY = high;
    final span = highY - lowY;
    final pad = span == 0 ? (highY.abs() * 0.1 + 1) : span * 0.14;
    final minX = measured.first.x;
    final maxX = measured.last.x;

    final segments = <List<TrendChartPoint>>[];
    var current = <TrendChartPoint>[];
    TrendChartPoint? previous;
    for (final point in points) {
      if (point.value == null) {
        if (current.isNotEmpty) {
          segments.add(current);
          current = [];
        }
        previous = null;
        continue;
      }
      if (previous != null && point.x - previous.x > 1.5) {
        segments.add(current);
        current = [];
      }
      current.add(point);
      previous = point;
    }
    if (current.isNotEmpty) segments.add(current);

    final last = measured.last;
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX == minX ? minX + 1 : maxX,
        minY: minY ?? lowY - pad,
        maxY: maxY ?? highY + pad,
        titlesData: const FlTitlesData(show: false),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            if (low != null && high != null)
              HorizontalRangeAnnotation(y1: low, y2: high, color: td.well),
          ],
        ),
        lineBarsData: [
          for (final segment in segments)
            LineChartBarData(
              spots: [
                for (final point in segment) FlSpot(point.x, point.value!),
              ],
              isCurved: false,
              color: td.ink,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: false),
            ),
          LineChartBarData(
            spots: [FlSpot(last.x, last.value!)],
            color: Colors.transparent,
            barWidth: 0,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  FlDotCirclePainter(radius: 4, color: td.ac, strokeWidth: 0),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pale skeleton bars of the empty and unavailable cards.
class TrendSkeletonBars extends StatelessWidget {
  const TrendSkeletonBars({
    super.key,
    required this.heights,
    required this.barWidth,
    this.barColor,
  });

  final List<double> heights;
  final double barWidth;
  final Color? barColor;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final color = barColor ?? td.dl;
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.bottomLeft,
        minWidth: 0,
        maxWidth: double.infinity,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp4,
          children: [
            for (final barHeight in heights)
              Container(width: barWidth, height: barHeight, color: color),
          ],
        ),
      ),
    );
  }
}

/// A small caps label, as the frames draw above values and rows.
class TrendCaption extends StatelessWidget {
  const TrendCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: 1.3,
      ),
    );
  }
}

/// The bar heights the no-minutes card draws.
const List<double> trendNoMinutesBars = [
  10, 39, 68, 35, 64, 31, 60, 27, 56, 23, 52, 19, 48, 15, 44, 11, 40, 69, 36,
  65, 32, 61, 28, 57,
];

/// The bar heights the unavailable card draws.
const List<double> trendUnavailableBars = [
  10, 41, 30, 19, 50, 39, 28, 17, 48, 37, 26, 15, 46, 35, 24, 13, 44, 33, 22,
  11, 42, 31,
];
