// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_bands.dart';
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
  const TrendStats({super.key, required this.tiles, this.large = false});

  final List<(String, String)> tiles;

  /// The taller tile the Day and M frames draw: 58 high with a value-size
  /// number instead of 50 high with a title-size number.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (final (label, value) in tiles)
          Expanded(
            child: Container(
              height: large
                  ? TdSize.sp40 + TdSize.sp18
                  : TdSize.sp40 + TdSize.sp10,
              padding: EdgeInsets.symmetric(
                vertical: large ? TdSize.sp9 : TdSize.sp8,
                horizontal: TdSize.sp10,
              ),
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: large ? TdSize.sp2 : TdSize.sp1,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: large ? TdSize.fsCaption : TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                      letterSpacing: large ? 0 : 0.7,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: large ? TdSize.fsValue : TdSize.fsTitleSm,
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

/// Three band tiles: a label and its count, from a period's band counts.
///
/// The labels carry the metric's own wording, so the same tiles read In range
/// / High / Low for Temp and Hard / Steady / Easy for Load.
class TrendBandTiles extends StatelessWidget {
  const TrendBandTiles({
    super.key,
    required this.counts,
    required this.labels,
    this.large = false,
  });

  final BandCounts counts;

  /// The three tile labels, in good, fair and low order.
  final List<String> labels;

  /// Draws the taller 58 px tiles the Day and M frames use.
  final bool large;

  @override
  Widget build(BuildContext context) {
    return TrendStats(
      large: large,
      tiles: [
        (labels[0], counts.good.toString()),
        (labels[1], counts.fair.toString()),
        (labels[2], counts.low.toString()),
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

/// One bar per day or bucket, coloured by band and with today in accent.
///
/// The tallest value sets the domain with headroom, as the Pen frames draw it.
/// A null Temp, Sleep hrs or In bed value draws no bar; a null Load or
/// Calories value is a zero-height bar, since a day without a workout is 0.
class TrendBarChart extends StatelessWidget {
  const TrendBarChart({super.key, required this.values, required this.metric});

  final List<double?> values;
  final BandedMetric metric;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final measured = [
      for (final value in values)
        if (value != null) value,
    ];
    if (measured.isEmpty) return const SizedBox.shrink();
    final maxValue = measured.reduce((a, b) => a > b ? a : b);
    final maxY = maxValue <= 0 ? 1.0 : maxValue * 1.18;
    final count = values.length;
    final gap = count > 12 ? TdSize.sp3 : TdSize.sp6;
    return LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = count > 12
            ? TdSize.sp6 + 0.5
            : (constraints.maxWidth - gap * (count - 1)) / count;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var index = 0; index < count; index++)
              _bar(
                td: td,
                height: (values[index] ?? 0) / maxY * constraints.maxHeight,
                width: barWidth,
                band: trendBand(metric, values[index]),
                today: index == count - 1,
              ),
          ],
        );
      },
    );
  }

  Widget _bar({
    required TdColors td,
    required double height,
    required double width,
    required TrendBand? band,
    required bool today,
  }) {
    final color = today
        ? td.ac
        : switch (band) {
            TrendBand.good || TrendBand.fair => td.dg,
            TrendBand.low => td.dl,
            null => null,
          };
    if (color == null) return SizedBox(width: width);
    return Container(
      width: width,
      height: height.clamp(0, double.infinity),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(TdSize.rBarLg),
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
  const TrendCaption(this.text, {super.key, this.maxLines = 1});

  final String text;

  /// The 6M Calories caption wraps to two lines; every other caption is one.
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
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

/// The card that holds a metric's band dots.
///
/// W and M draw one dot per day and 6M draws one dot per fifteen-day bucket.
/// A null band is an empty ring, and the last dot is always today. The head
/// pill counts the dots in [chipBand].
class TrendDotsCard extends StatelessWidget {
  const TrendDotsCard({
    super.key,
    required this.title,
    required this.chipWord,
    required this.chipBand,
    required this.dots,
    this.perRow,
  });

  final String title;

  /// The word after the count in the head pill, e.g. normal or steady.
  final String chipWord;

  /// The band the head pill counts, e.g. good for normal or fair for steady.
  final TrendBand chipBand;

  final List<TrendBand?> dots;

  /// Dots per row, for a row that wraps twelve dots into ten and two.
  final int? perRow;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final counted = dots.where((band) => band == chipBand).length;
    final perRow = this.perRow ?? (dots.length > 12 ? 10 : dots.length);
    final rowGap = dots.length <= perRow ? TdSize.sp4 : TdSize.sp8;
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
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TrendCaption(title),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp6,
                  horizontal: TdSize.sp12,
                ),
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  '$counted $chipWord',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              for (var start = 0; start < dots.length; start += perRow)
                Row(
                  spacing: rowGap,
                  children: [
                    for (
                      var index = start;
                      index < dots.length && index < start + perRow;
                      index++
                    )
                      TdDot(
                        kind: _kind(dots[index], index == dots.length - 1),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  DotKind _kind(TrendBand? band, bool today) {
    if (today) return DotKind.today;
    return switch (band) {
      TrendBand.good => DotKind.good,
      TrendBand.fair => DotKind.fair,
      TrendBand.low => DotKind.low,
      null => DotKind.empty,
    };
  }
}

/// The card of labelled rows a Day frame draws below its chart.
class TrendRowsCard extends StatelessWidget {
  const TrendRowsCard({
    super.key,
    required this.rows,
    this.caption,
    this.dividers = false,
  });

  final List<(String, String)> rows;

  /// A small caps head above the rows, e.g. TODAY.
  final String? caption;

  /// Draws the Pen hairline above every row after the first.
  final bool dividers;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final head = caption;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (head != null)
            Padding(
              padding: const EdgeInsets.only(
                top: TdSize.sp8,
                bottom: TdSize.sp2,
              ),
              child: TrendCaption(head),
            ),
          for (final (index, (label, value)) in rows.indexed)
            Container(
              height: TdSize.sp40 + TdSize.sp1,
              decoration: dividers && index > 0
                  ? BoxDecoration(
                      border: Border(top: BorderSide(color: td.line)),
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwBold,
                        color: td.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
