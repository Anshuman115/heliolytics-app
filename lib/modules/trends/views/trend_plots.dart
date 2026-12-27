import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// How a plot writes one of its values, without the unit.
typedef TrendValueText = String Function(double value);

String trendWhole(double value) => value.round().toString();
String trendOneDecimal(double value) => value.toStringAsFixed(1);

/// A degree offset with its sign, and none once it rounds to zero.
String trendSigned(double value) => formatSigned(value, 1);

(double low, double high)? _extremes(Iterable<double?> values) {
  double? low;
  double? high;
  for (final value in values) {
    if (value == null) continue;
    low = low == null ? value : math.min(low, value);
    high = high == null ? value : math.max(high, value);
  }
  return low == null || high == null ? null : (low, high);
}

/// The labels under a plot: where it starts, where it ends, and one fact
/// between them. The fact takes its own line when the row has no room for it.
class TrendAxis extends StatelessWidget {
  const TrendAxis({
    super.key,
    required this.start,
    required this.end,
    this.middle,
    this.middleAt,
    this.caps = false,
  });

  final String start;
  final String end;
  final String? middle;

  /// Where on the axis [middle] belongs, from 0 to 1; null centres it.
  final double? middleAt;

  /// The heavier spaced style the line frames draw their dates in.
  final bool caps;

  static const double _gap = TdSize.sp8;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: caps ? TdSize.fsXs : TdSize.fsCaption,
      fontWeight: caps ? TdWeight.fwSemibold : TdWeight.fwRegular,
      letterSpacing: caps ? 1 : null,
      color: context.td.mut,
    );
    final middleText = middle;
    final ends = [Text(start, style: style), Text(end, style: style)];
    final spread = SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: _gap,
        children: ends,
      ),
    );
    if (middleText == null) return spread;
    final startWidth = textWidth(context, start, style);
    final middleWidth = textWidth(context, middleText, style);
    final endWidth = textWidth(context, end, style);
    final fact = Text(middleText, textAlign: TextAlign.center, style: style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final first = startWidth + _gap;
        final last = width - endWidth - _gap - middleWidth;
        if (last < first) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [spread, fact],
          );
        }
        final at = middleAt ?? 0.5;
        return Row(
          children: [
            ends.first,
            SizedBox(
              width:
                  (width * at - middleWidth / 2).clamp(first, last) -
                  startWidth,
            ),
            fact,
            const Spacer(),
            ends.last,
          ],
        );
      },
    );
  }
}

/// A day's readings on the full 00:00 to 23:59 axis, with the time of the
/// latest one.
class TrendDayLine extends StatelessWidget {
  const TrendDayLine({
    super.key,
    required this.metric,
    required this.unit,
    required this.points,
    required this.height,
    this.format = trendWhole,
    this.bandLow,
    this.bandHigh,
    this.minY,
    this.maxY,
    this.count,
    this.picked,
    this.onPick,
  });

  /// See [TrendLineChart.picked].
  final TrendChartPoint? picked;

  /// Gets the minute of the day under a tap or a sideways drag.
  final ValueChanged<double>? onPick;

  final String metric;
  final String unit;
  final List<TrendChartPoint> points;
  final double height;
  final TrendValueText format;
  final double? bandLow;
  final double? bandHigh;
  final double? minY;
  final double? maxY;

  /// The number of readings, for the cards that have no tile for it.
  final String? count;

  @override
  Widget build(BuildContext context) {
    final start = TrendsCopy.clockAt(0);
    final end = TrendsCopy.clockAt(trendDayLastMinute);
    TrendChartPoint? latest;
    for (final point in points) {
      if (point.value != null) latest = point;
    }
    final extremes = _extremes([for (final point in points) point.value]);
    final latestTime = latest == null ? null : TrendsCopy.clockAt(latest.x);
    final readings = count;
    final line = TrendLineChart(
      points: points,
      bandLow: bandLow,
      bandHigh: bandHigh,
      minY: minY,
      maxY: maxY,
      minX: 0,
      maxX: trendDayLastMinute,
      picked: picked,
    );
    return ChartSummary(
      label: ChartCopy.summary(
        metric: metric,
        from: start,
        to: end,
        range: extremes == null
            ? null
            : ChartCopy.range(
                format(extremes.$1),
                format(extremes.$2),
                unit,
              ),
        latest: latest == null
            ? null
            : ChartCopy.latest(
                format(latest.value!),
                unit,
                latestTime!,
              ),
        gaps: ChartCopy.gaps(
          math.max(0, TrendLineChart.runsOf(points).length - 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            height: height,
            child: switch (onPick) {
              null => line,
              final onPick => LayoutBuilder(
                builder: (context, constraints) {
                  void pick(Offset at) => onPick(
                    (at.dx / constraints.maxWidth).clamp(0.0, 1.0) *
                        trendDayLastMinute,
                  );
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) => pick(details.localPosition),
                    onHorizontalDragStart: (details) =>
                        pick(details.localPosition),
                    onHorizontalDragUpdate: (details) =>
                        pick(details.localPosition),
                    child: line,
                  );
                },
              ),
            },
          ),
          TrendAxis(
            start: start,
            middle: [
              if (readings != null) TrendsCopy.pointCount(readings),
              if (latestTime != null) TrendsCopy.latestAt(latestTime),
            ].join(' · '),
            middleAt: readings != null || latest == null
                ? null
                : latest.x / trendDayLastMinute,
            end: end,
          ),
        ],
      ),
    );
  }
}

/// A period's daily or bucketed values as a line, with the measured low and
/// high beside their own heights, and its dates and named band below.
class TrendRangeLine extends StatelessWidget {
  const TrendRangeLine({
    super.key,
    required this.metric,
    required this.unit,
    required this.points,
    required this.fromDayKey,
    required this.toDayKey,
    required this.height,
    this.format = trendWhole,
    this.bandLow,
    this.bandHigh,
    this.bandName = TrendsCopy.usual,
    this.minY,
    this.maxY,
  });

  final String metric;
  final String unit;
  final List<TrendPoint> points;
  final String? fromDayKey;
  final String? toDayKey;
  final double height;
  final TrendValueText format;
  final double? bandLow;
  final double? bandHigh;

  /// What the shaded band is: the wearer's usual range, or a normal one.
  final String bandName;
  final double? minY;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final from = fromDayKey;
    final to = toDayKey;
    if (from == null || to == null) return SizedBox(height: height);
    final start = TrendsCopy.axisDate(from);
    final end = TrendsCopy.axisDate(to);
    final chart = TrendLineChart(
      points: [
        for (final (index, point) in points.indexed)
          TrendChartPoint(x: index.toDouble(), value: point.value),
      ],
      bandLow: bandLow,
      bandHigh: bandHigh,
      minY: minY,
      maxY: maxY,
    );
    final extremes = _extremes([for (final point in points) point.value]);
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwSemibold,
      letterSpacing: 1,
      height: 1.3,
      color: context.td.mut,
    );
    final labels = <(double, String)>[];
    if (extremes != null) {
      final low = ChartCopy.withUnit(format(extremes.$1), unit);
      final high = ChartCopy.withUnit(format(extremes.$2), unit);
      labels.add((extremes.$2, high));
      if (low != high) labels.add((extremes.$1, low));
    }
    final band = switch ((bandLow, bandHigh)) {
      (final low?, final high?) when extremes != null => TrendsCopy.band(
        bandName,
        format(low),
        format(high),
        unit,
      ),
      _ => null,
    };
    final gutter = labels.isEmpty
        ? 0.0
        : TdSize.sp14 +
              labels
                  .map((label) => textWidth(context, label.$2, style))
                  .reduce(math.max);
    final summary = ChartCopy.summary(
      metric: metric,
      from: start,
      to: end,
      range: extremes == null
          ? null
          : ChartCopy.range(format(extremes.$1), format(extremes.$2), unit),
      gaps: ChartCopy.missing(
        points.where((point) => point.value == null).length,
        points.length,
      ),
    );
    return ChartSummary(
      label: band == null ? summary : '$summary. $band',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: chart),
                SizedBox(
                  width: gutter,
                  child: _SideLabels(
                    labels: labels,
                    domain: chart.yDomain,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(right: gutter),
            child: TrendAxis(start: start, middle: band, end: end, caps: true),
          ),
        ],
      ),
    );
  }
}

/// Labels beside a line, each as near its own value as the others allow.
class _SideLabels extends StatelessWidget {
  const _SideLabels({
    required this.labels,
    required this.domain,
    required this.style,
  });

  final List<(double value, String text)> labels;
  final (double bottom, double top)? domain;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final frame = domain;
    if (frame == null) return const SizedBox.shrink();
    final (bottom, top) = frame;
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        style.height!;
    final sorted = [...labels]..sort((a, b) => b.$1.compareTo(a.$1));
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final tops = <double>[];
        for (final (value, _) in sorted) {
          final wanted = (top - value) / (top - bottom) * height - line / 2;
          tops.add(
            math.max(wanted, tops.isEmpty ? 0 : tops.last + line),
          );
        }
        var floor = height;
        for (var index = tops.length - 1; index >= 0; index--) {
          tops[index] = math.min(tops[index], floor - line);
          floor = tops[index];
        }
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, (_, text)) in sorted.indexed)
              Positioned(
                right: 0,
                top: tops[index],
                child: Text(text, maxLines: 1, softWrap: false, style: style),
              ),
          ],
        );
      },
    );
  }
}

/// A period's daily or bucketed values as bars, with its dates and measured
/// low and high below.
class TrendRangeBars extends StatelessWidget {
  const TrendRangeBars({
    super.key,
    required this.metric,
    required this.unit,
    required this.values,
    required this.colors,
    required this.fromDayKey,
    required this.toDayKey,
    required this.height,
    required this.gap,
    this.format = trendWhole,
    this.maxY,
    this.months = false,
    this.outlines,
    this.markLatest = false,
  });

  /// See [TrendBarChart.outlines].
  final List<Color?>? outlines;

  /// Marks a measured last value with a dot, for bars whose colours already
  /// say something else.
  final bool markLatest;

  final String metric;
  final String unit;
  final List<double?> values;
  final List<Color> colors;
  final String? fromDayKey;
  final String? toDayKey;
  final double height;
  final double gap;
  final TrendValueText format;
  final double? maxY;

  /// Names the months at the ends, for a six-month frame.
  final bool months;

  @override
  Widget build(BuildContext context) {
    final from = fromDayKey;
    final to = toDayKey;
    if (from == null || to == null) return SizedBox(height: height);
    final start = TrendsCopy.axisDate(from, months: months);
    final end = TrendsCopy.axisDate(to, months: months);
    final extremes = _extremes(values);
    return ChartSummary(
      label: ChartCopy.summary(
        metric: metric,
        from: start,
        to: end,
        range: extremes == null
            ? null
            : ChartCopy.range(
                format(extremes.$1),
                format(extremes.$2),
                unit,
              ),
        gaps: ChartCopy.missing(
          values.where((value) => value == null).length,
          values.length,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          SizedBox(
            height: height,
            child: TrendBarChart(
              values: values,
              colors: colors,
              gap: gap,
              maxY: maxY,
              outlines: outlines,
              latest: markLatest && values.isNotEmpty ? values.length - 1 : null,
            ),
          ),
          TrendAxis(
            start: start,
            middle: extremes == null
                ? null
                : TrendsCopy.lowHigh(
                    format(extremes.$1),
                    format(extremes.$2),
                    unit,
                  ),
            end: end,
          ),
        ],
      ),
    );
  }
}
