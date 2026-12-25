// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/td_big_number.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';

/// The x of 23:59 on a chart of the day's minutes.
const double trendDayLastMinute = 1439;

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
                child: TdBigNumber(
                  value: value,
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

/// The hero row inside a card: a caption, a display-sm number with an optional
/// unit, and a trailing widget at the top right.
///
/// The Day frame trails a date and a band pill, the W, M and 6M frames trail
/// the TODAY chip. The caption may take two lines, as the six-month Load frame
/// draws it.
class TrendCardHero extends StatelessWidget {
  const TrendCardHero({
    super.key,
    required this.caption,
    required this.value,
    this.unit,
    this.trailing,
    this.captionLines = 1,
  });

  final String caption;
  final String value;
  final String? unit;
  final Widget? trailing;
  final int captionLines;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final unitText = unit;
    final trailingWidget = trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              TrendCaption(caption, maxLines: captionLines),
              SizedBox(
                height: TdSize.sp64,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp6,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: TdBigNumber(
                          value: value,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsDisplaySm,
                            fontWeight: TdWeight.fwBold,
                            color: td.ink,
                            letterSpacing: -2.5,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                    if (unitText != null)
                      Text(
                        unitText,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.mut,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (trailingWidget != null) trailingWidget,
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
                  : TdSize.sp40 + TdSize.sp22,
              padding: EdgeInsets.symmetric(
                vertical: large ? TdSize.sp9 : TdSize.sp12,
                horizontal: TdSize.sp10,
              ),
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: large ? TdSize.sp2 : TdSize.sp5,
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
    this.ticks,
    this.periodLabel,
    this.bandLabel,
    this.footer,
    this.pagedPeriod = false,
    this.onPreviousPeriod,
    this.onNextPeriod,
  });

  /// The period nav's paging, handed to [TrendPeriodNav]: whether the frame
  /// pages and the two arrow taps.
  final bool pagedPeriod;
  final VoidCallback? onPreviousPeriod;
  final VoidCallback? onNextPeriod;

  final Widget chart;
  final double chartHeight;
  final double gap;
  final String? caption;

  /// A row of axis labels drawn right under the chart, as the year frame
  /// draws its month names.
  final Widget? ticks;
  final String? periodLabel;
  final String? bandLabel;

  /// A last line in its own style, for the frames whose closing sentence is
  /// not the caption size. The year frame uses it for the week range.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final captionText = caption;
    final label = periodLabel;
    final band = bandLabel;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          SizedBox(height: chartHeight, child: chart),
          if (ticks != null) ticks!,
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
          if (label != null)
            TrendPeriodNav(
              label: label,
              paged: pagedPeriod,
              onPrevious: onPreviousPeriod,
              onNext: onNextPeriod,
            ),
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
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

/// The two range arrows and the selected range label.
///
/// A frame that pages sets [paged] and passes [onPrevious] and [onNext]; a
/// paged arrow without its tap is dim. Unpaged ranges show just the dates.
class TrendPeriodNav extends StatelessWidget {
  const TrendPeriodNav({
    super.key,
    required this.label,
    this.paged = false,
    this.onPrevious,
    this.onNext,
  });

  /// The keys the two arrows carry, for taps in tests.
  static const Key previousKey = ValueKey('trend-period-previous');
  static const Key nextKey = ValueKey('trend-period-next');

  final String label;
  final bool paged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (!paged)
          const SizedBox(width: TdSize.sp26)
        else
          TdTap(
            key: previousKey,
            label: TrendsCopy.previousPeriod,
            onTap: onPrevious,
            child: Container(
              width: TdSize.sp26,
              height: TdSize.sp26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(
                TdIcons.chevronLeft,
                size: TdSize.sp14,
                color: onPrevious == null ? td.dim : td.ink,
              ),
            ),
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
        if (!paged)
          const SizedBox(width: TdSize.sp26)
        else
          TdTap(
            key: nextKey,
            label: TrendsCopy.nextPeriod,
            onTap: onNext,
            child: Container(
              width: TdSize.sp26,
              height: TdSize.sp26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: onNext == null ? null : td.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(
                TdIcons.chevronRight,
                size: TdSize.sp14,
                color: onNext == null ? td.dim : td.ink,
              ),
            ),
          ),
      ],
    );
  }
}

/// A metric line with an optional usual band and the latest point marked.
///
/// Points are in x order. A jump larger than one x step starts a new segment,
/// so missing days and unmeasured minutes stay unconnected. The x domain spans
/// every point, measured or not, so a range with empty buckets keeps each
/// value at its own place on the axis.
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.points,
    this.bandLow,
    this.bandHigh,
    this.minY,
    this.maxY,
    this.minX,
    this.maxX,
  });

  final List<TrendChartPoint> points;
  final double? bandLow;
  final double? bandHigh;

  /// The y frame OpenPencil draws. It grows on the side a value crosses.
  final double? minY;
  final double? maxY;

  /// The x span, when the axis labels name one wider than the points.
  final double? minX;
  final double? maxX;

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
    final (bottom, top) = minY == null || maxY == null
        ? (lowY - pad, highY + pad)
        : chartLineBounds(
            values,
            bandLow: low,
            bandHigh: high,
            minY: minY,
            maxY: maxY,
          );
    final left = minX ?? points.first.x;
    final right = maxX ?? points.last.x;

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
        minX: left,
        maxX: right == left ? left + 1 : right,
        minY: bottom,
        maxY: top,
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
              dotData: FlDotData(
                show: segment.length == 1,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 1.5,
                      color: td.ink,
                      strokeWidth: 0,
                    ),
              ),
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

class TrendBarChart extends StatelessWidget {
  const TrendBarChart({
    super.key,
    required this.values,
    required this.colors,
    required this.gap,
    this.maxY,
  });

  final List<double?> values;

  /// One colour per value, in the same order.
  final List<Color> colors;

  /// The space between two bars.
  final double gap;

  /// The domain top, for the frames whose OpenPencil bars share one scale across
  /// periods; a taller bar raises it. Null lets the tallest bar set the domain.
  final double? maxY;

  /// The OpenPencil's tallest bar fills 95 of the 112 px chart, so the bar domain
  /// runs the tallest value up to the rest of the height.
  static const double _filledShare = 0.85;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    final drawn = [for (final value in values) value ?? 0.0];
    final tallest = drawn.fold(0.0, (a, b) => b > a ? b : a);
    final fixed = maxY;
    final domain = fixed != null
        ? math.max(fixed, tallest)
        : (tallest == 0 ? 1.0 : tallest / _filledShare);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - gap * (values.length - 1)) / values.length;
        return BarChart(
          BarChartData(
            minY: 0,
            maxY: domain,
            alignment: BarChartAlignment.spaceBetween,
            barGroups: [
              for (var index = 0; index < values.length; index++)
                BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: drawn[index],
                      width: width.clamp(0, double.infinity),
                      color: colors[index],
                      borderRadius: BorderRadius.circular(TdSize.rBarLg),
                    ),
                  ],
                ),
            ],
            titlesData: const FlTitlesData(show: false),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(enabled: false),
          ),
        );
      },
    );
  }
}

/// The six-month bar colours: each bar takes the colour of its matching month
/// dot in the frame's dots card, and today's bar takes the accent.
///
/// The dots card maps a band to a [DotKind], so the bars reuse that mapping:
/// good is the filled dot, fair the fair ring, low the low dot and an empty
/// dot is as pale as a low bar.
List<Color> trendSixMonthBarColors(TdColors td, List<TrendBand?> dots) => [
  for (var index = 0; index < dots.length; index++)
    switch (trendDotKind(dots[index], today: index == dots.length - 1)) {
      DotKind.good => td.dg,
      DotKind.fair => td.df,
      DotKind.low || DotKind.empty || DotKind.pending => td.dl,
      DotKind.today => td.ac,
    },
];

/// The dot one band draws in a dots card; the last dot is always today.
DotKind trendDotKind(TrendBand? band, {required bool today}) {
  if (today) return DotKind.today;
  return switch (band) {
    TrendBand.good => DotKind.good,
    TrendBand.fair => DotKind.fair,
    TrendBand.low => DotKind.low,
    null => DotKind.empty,
  };
}

/// The pale skeleton bars of the empty and unavailable cards.
class TrendSkeletonBars extends StatelessWidget {
  const TrendSkeletonBars({
    super.key,
    required this.heights,
    required this.barWidth,
    this.barColor,
    this.gap = TdSize.sp4,
  });

  final List<double> heights;
  final double barWidth;
  final Color? barColor;

  /// The space between two bars. The year frame draws 52 bars, so it closes
  /// the gap to sp2.
  final double gap;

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
          spacing: gap,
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

/// The bar heights the unavailable card draws.
const List<double> trendUnavailableBars = [
  10,
  41,
  30,
  19,
  50,
  39,
  28,
  17,
  48,
  37,
  26,
  15,
  46,
  35,
  24,
  13,
  44,
  33,
  22,
  11,
  42,
  31,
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
    this.rowGap,
  });

  final String title;

  /// The word after the count in the head pill, e.g. normal or steady.
  final String chipWord;

  /// The band the head pill counts, e.g. good for normal or fair for steady.
  final TrendBand chipBand;

  final List<TrendBand?> dots;

  /// How many dots one row holds. Defaults to ten above twelve dots and to
  /// every dot otherwise.
  final int? perRow;

  /// The gap between dots. Defaults to four for twelve dots and eight
  /// otherwise.
  final double? rowGap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final counted = dots.where((band) => band == chipBand).length;
    final perRowCount = perRow ?? (dots.length > 12 ? 10 : dots.length);
    final gap = rowGap ?? (dots.length == 12 ? TdSize.sp4 : TdSize.sp8);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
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
              for (var start = 0; start < dots.length; start += perRowCount)
                Row(
                  spacing: gap,
                  children: [
                    for (
                      var index = start;
                      index < dots.length && index < start + perRowCount;
                      index++
                    )
                      TdDot(
                        kind: trendDotKind(
                          dots[index],
                          today: index == dots.length - 1,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The card of labelled rows a Day frame draws below its chart.
class TrendRowsCard extends StatelessWidget {
  const TrendRowsCard({
    super.key,
    required this.rows,
    this.caption,
    this.divided = false,
  });

  final List<(String, String)> rows;

  /// A small caps line above the rows, as the Load Day frame draws TODAY.
  final String? caption;

  /// Draws a hairline above every row but the first.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final captionText = caption;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (captionText != null)
            SizedBox(
              height: TdSize.sp24,
              child: Padding(
                padding: const EdgeInsets.only(
                  top: TdSize.sp8,
                  bottom: TdSize.sp2,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TrendCaption(captionText),
                ),
              ),
            ),
          for (final (index, (label, value)) in rows.indexed)
            SizedBox(
              height: TdSize.sp40 + TdSize.sp1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: divided && index > 0
                      ? Border(top: BorderSide(color: td.line))
                      : null,
                ),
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
            ),
        ],
      ),
    );
  }
}

/// The hero card of the Day frames that draw the value and a status pill: Avg
/// HR, Efficiency and the sleep rows.
class TrendDayValueCard extends StatelessWidget {
  const TrendDayValueCard({
    super.key,
    required this.caption,
    required this.value,
    required this.unit,
    this.statusWord,
  });

  final String caption;
  final String value;
  final String unit;

  /// The pill word, e.g. normal or good. No pill is drawn when null.
  final String? statusWord;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final word = statusWord;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                TrendCaption(caption),
                SizedBox(
                  height: TdSize.sp64,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: TdSize.sp6,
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
                              fontSize: TdSize.fsDisplaySm,
                              fontWeight: TdWeight.fwBold,
                              color: td.ink,
                              letterSpacing: -2.5,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        unit,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.mut,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp4,
            children: [
              if (word != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: TdSize.sp6,
                    horizontal: TdSize.sp12,
                  ),
                  decoration: BoxDecoration(
                    color: td.ac,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Text(
                    word,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The card that replaces a metric's range chart when the metric has no
/// long-range trend: a caption, a dashed outline with nine dash marks, and
/// the reason.
class TrendNoRangeCard extends StatelessWidget {
  const TrendNoRangeCard({
    super.key,
    required this.caption,
    required this.title,
    required this.reason,
  });

  final String caption;
  final String title;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          TrendCaption(caption),
          Container(
            height: 132,
            decoration: BoxDecoration(
              border: Border.all(color: td.dl, width: 2),
              borderRadius: BorderRadius.circular(TdSize.r22),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: TdSize.sp8,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp6,
                  children: [
                    for (var index = 0; index < 9; index++)
                      Container(
                        width: 18,
                        height: 3,
                        decoration: BoxDecoration(
                          color: td.df,
                          borderRadius: BorderRadius.circular(TdSize.rBar),
                        ),
                      ),
                  ],
                ),
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  reason,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
