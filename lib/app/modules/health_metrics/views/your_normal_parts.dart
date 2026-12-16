// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_copy.dart';

/// OpenPencil's own axis for each of the four overnight signals: the designer drew
/// the bars against these fixed ranges, and a band placed by formula does not
/// land where the frame puts it. A signal the export does not cover keeps one
/// band span either side.
(double, double)? _openPencilDomain(String? id) => switch (id) {
  'hrv' => (20, 80),
  'rhr' => (40, 70),
  'breath' => (10, 20),
  'temp' => (-1, 1),
  _ => null,
};

/// The personal ranges card: one row per overnight signal against its own
/// usual band, with today's value on the bar.
class YourNormalRangesCard extends StatelessWidget {
  const YourNormalRangesCard({
    super.key,
    required this.controller,
    this.building = false,
  });

  final YourNormalController controller;

  /// True while the bands are still being built: the bars draw dashes and the
  /// line reads how many nights are still needed.
  final bool building;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                building
                    ? YourNormalCopy.rangesBuildingCaption
                    : YourNormalCopy.rangesCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              _Key(color: td.df, label: YourNormalCopy.legendYourNormal),
              const SizedBox(width: TdSize.sp10),
              _Key(color: td.ink, label: YourNormalCopy.legendToday),
            ],
          ),
          for (final signal in controller.signals)
            _RangeBlock(
              signal: signal,
              nights: controller.baselineOf,
              building: building,
              onTap: () => controller.expand(signal.id),
            ),
        ],
      ),
    );
  }
}

/// One signal's 55 px block: its name and value, the bar and the band line.
class _RangeBlock extends StatelessWidget {
  const _RangeBlock({
    required this.signal,
    required this.nights,
    required this.building,
    required this.onTap,
  });

  final YourNormalSignal signal;
  final int nights;
  final bool building;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final low = signal.low;
    final high = signal.high;
    final today = signal.today;
    final dashed = building || low == null || high == null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                YourNormalCopy.signalName(signal.id),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                  height: 18 / TdSize.fsBody,
                ),
              ),
              const Spacer(),
              Text(
                today == null ? '' : YourNormalCopy.value(signal.id, today),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 14,
            child: CustomPaint(
              painter: _RangeBarPainter(
                domain: _openPencilDomain(signal.id),
                low: low,
                high: high,
                today: today,
                dashed: dashed,
                lineColor: td.line,
                bandColor: td.df,
                markerColor: td.ink,
                markerBorder: td.card,
              ),
            ),
          ),
          Text(
            dashed
                ? YourNormalCopy.rangeAfter(nights)
                : YourNormalCopy.band(signal.id, low, high),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}

/// The opened range's card: the signal's month chart over its usual band, the
/// low, middle and high figures and the three other signals below.
class YourNormalExpandedCard extends StatelessWidget {
  const YourNormalExpandedCard({super.key, required this.controller});

  final YourNormalController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final signal = controller.expandedSignal;
    if (signal == null) return const SizedBox.shrink();
    final others = controller.signals
        .where((entry) => entry.id != signal.id)
        .toList();
    final low = controller.expandedLow;
    final high = controller.expandedHigh;
    final ready =
        controller.trendStatus.value == LoadStatus.ready &&
        controller.chartHasValues;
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
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.collapse,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  YourNormalCopy.signalName(signal.id),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const Spacer(),
                Text(
                  signal.today == null
                      ? ''
                      : YourNormalCopy.value(signal.id, signal.today!),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const SizedBox(width: TdSize.sp6),
                Icon(TdIcons.chevronUp, size: TdSize.sp16, color: td.mut),
              ],
            ),
          ),
          if (!ready &&
              (controller.trendStatus.value == LoadStatus.failed ||
                  controller.trendStatus.value == LoadStatus.notConfigured))
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp2,
                    children: [
                      Text(
                        YourNormalCopy.chartUnavailable,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBody,
                          fontWeight: TdWeight.fwBold,
                          color: td.ink,
                          height: 18 / TdSize.fsBody,
                        ),
                      ),
                      Text(
                        YourNormalCopy.chartTryAgain,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          color: td.mut,
                          height: 15 / TdSize.fsSm,
                        ),
                      ),
                    ],
                  ),
                ),
                TdPill(
                  label: YourNormalCopy.chartRetry,
                  tone: PillTone.ink,
                  size: PillSize.compact,
                  onTap: controller.retryTrend,
                ),
              ],
            ),
          if (ready) ...[
            SizedBox(
              height: 84,
              child: CustomPaint(
                painter: _ExpandedChartPainter(
                  domain: _openPencilDomain(controller.expandedSignal?.id),
                  values: controller.chartValues,
                  low: low,
                  high: high,
                  bandColor: td.well,
                  lineColor: td.ink,
                  pointColor: td.ac,
                  pointBorder: td.ink,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in YourNormalCopy.axisLabels(
                  controller.chartFromDayKey,
                  controller.chartToDayKey,
                ))
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
              ],
            ),
            if (low != null &&
                high != null &&
                controller.expandedMiddle != null)
              Row(
                spacing: TdSize.sp8,
                children: [
                  _Figure(
                    label: YourNormalCopy.figureLow,
                    value: YourNormalCopy.figure(signal.id, low),
                  ),
                  _Figure(
                    label: YourNormalCopy.figureMiddle,
                    value: YourNormalCopy.figure(
                      signal.id,
                      controller.expandedMiddle!,
                    ),
                  ),
                  _Figure(
                    label: YourNormalCopy.figureHigh,
                    value: YourNormalCopy.figure(signal.id, high),
                  ),
                ],
              ),
            if (controller.expandedPreviousLow != null &&
                controller.expandedPreviousHigh != null)
              Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.history, size: TdSize.fsTitleSm, color: td.acx),
                  Text(
                    YourNormalCopy.wasIn(
                      YourNormalCopy.band(
                        signal.id,
                        controller.expandedPreviousLow!,
                        controller.expandedPreviousHigh!,
                      ),
                      YourNormalCopy.previousMonth(controller.dayKey.value),
                    ),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                    ),
                  ),
                ],
              ),
          ],
          for (final other in others)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => controller.toggle(other.id),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: td.line, width: 1)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: TdSize.sp12,
                  children: [
                    Text(
                      YourNormalCopy.signalName(other.id),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwMedium,
                        color: td.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      other.today == null
                          ? ''
                          : YourNormalCopy.value(other.id, other.today!),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwBold,
                        color: td.ink,
                        height: 18 / TdSize.fsBody,
                      ),
                    ),
                    Icon(TdIcons.chevronDown, size: TdSize.sp16, color: td.mut),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One of the opened range's three figures: LOW, MIDDLE or HIGH.
class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Expanded(
      child: Container(
        height: 50,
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
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
                height: 20 / TdSize.fsTitleSm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A legend key in the ranges head: a 10 px filled circle and its word.
class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp5,
      children: [
        Container(
          width: TdSize.sp10,
          height: TdSize.sp10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: context.td.mut,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}

/// The 288 x 14 bar: the scale, the usual band and today's marker.
class _RangeBarPainter extends CustomPainter {
  const _RangeBarPainter({
    this.domain,
    required this.low,
    required this.high,
    required this.today,
    required this.dashed,
    required this.lineColor,
    required this.bandColor,
    required this.markerColor,
    required this.markerBorder,
  });

  /// The axis OpenPencil drew for this signal, which places the band where the
  /// export puts it; null keeps one band span either side.
  final (double, double)? domain;

  final double? low;
  final double? high;
  final double? today;
  final bool dashed;
  final Color lineColor;
  final Color bandColor;
  final Color markerColor;
  final Color markerBorder;

  static const double _markerSize = 12;
  static const int _dashCount = 8;
  static const double _dashWidth = 4.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.height / 2;
    canvas.drawRect(
      Rect.fromLTWH(0, center - 1, size.width, 2),
      Paint()..color = lineColor,
    );
    final band = _band(size.width);
    if (dashed) {
      final paint = Paint()..color = bandColor;
      final span = band.width - _dashWidth;
      final step = span / (_dashCount - 1);
      for (var index = 0; index < _dashCount; index++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(band.left + step * index, center - 6, _dashWidth, 4),
            const Radius.circular(TdSize.rBar),
          ),
          paint,
        );
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(band.left, center - 6, band.width, 12),
          const Radius.circular(TdSize.rSm),
        ),
        Paint()..color = bandColor.withValues(alpha: 0.35),
      );
    }
    final marker = _markerX(size.width);
    if (marker == null) return;
    canvas.drawCircle(
      Offset(marker, center),
      _markerSize / 2,
      Paint()..color = markerBorder,
    );
    canvas.drawCircle(
      Offset(marker, center),
      _markerSize / 2 - 2,
      Paint()..color = markerColor,
    );
  }

  /// The usual band's span; a building signal keeps a 24 % placeholder so the
  /// dashes and the marker still read.
  Rect _band(double width) {
    final from = low;
    final to = high;
    if (dashed || from == null || to == null) {
      return Rect.fromLTWH(width * 0.38, 0, width * 0.24, 0);
    }
    final (domainLow, domainHigh) = _domain();
    final domainSpan = math.max(domainHigh - domainLow, 0.0001);
    final left = (from - domainLow) / domainSpan * width;
    return Rect.fromLTWH(left, 0, (to - from) / domainSpan * width, 0);
  }

  /// The bar's value range: OpenPencil's axis for the signal, or one band span each
  /// side when the export has none.
  (double, double) _domain() {
    final axis = domain;
    if (axis != null) return axis;
    final from = low ?? 0;
    final to = high ?? 1;
    final span = math.max(to - from, 0.0001);
    return (from - span, to + span);
  }

  /// Today's place along the same domain, or null without a value.
  double? _markerX(double width) {
    final value = today;
    if (value == null) return null;
    final from = low;
    final to = high;
    if (dashed || from == null || to == null) {
      return width * 0.5;
    }
    final (domainLow, domainHigh) = _domain();
    final domainSpan = math.max(domainHigh - domainLow, 0.0001);
    return (((value - domainLow) / domainSpan) * width).clamp(0, width);
  }

  @override
  bool shouldRepaint(_RangeBarPainter old) =>
      old.domain != domain ||
      old.low != low ||
      old.high != high ||
      old.today != today ||
      old.dashed != dashed ||
      old.lineColor != lineColor ||
      old.bandColor != bandColor ||
      old.markerColor != markerColor ||
      old.markerBorder != markerBorder;
}

/// The opened signal's month: a well band for the usual range, the served
/// line over it and today's point at the right edge.
class _ExpandedChartPainter extends CustomPainter {
  const _ExpandedChartPainter({
    this.domain,
    required this.values,
    required this.low,
    required this.high,
    required this.bandColor,
    required this.lineColor,
    required this.pointColor,
    required this.pointBorder,
  });

  final List<double?> values;

  /// OpenPencil's axis for the signal, or null for a margin around the band.
  final (double, double)? domain;

  final double? low;
  final double? high;
  final Color bandColor;
  final Color lineColor;
  final Color pointColor;
  final Color pointBorder;

  static const double _pointSize = 10;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, size.height / 8, size.width, size.height * 0.5),
      Paint()..color = bandColor,
    );
    if (values.isEmpty) return;
    final domain = _domain();
    double y(double value) =>
        size.height * (domain.$2 - value) / (domain.$2 - domain.$1);
    double x(int index) => values.length == 1
        ? size.width
        : index / (values.length - 1) * size.width;
    final path = Path();
    var open = false;
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) {
        open = false;
        continue;
      }
      final point = Offset(x(index), y(value));
      if (open) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
        open = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    var lastIndex = -1;
    var lastValue = 0.0;
    for (var index = values.length - 1; index >= 0; index--) {
      final value = values[index];
      if (value != null) {
        lastIndex = index;
        lastValue = value;
        break;
      }
    }
    if (lastIndex < 0) return;
    final center = Offset(
      x(lastIndex).clamp(_pointSize / 2, size.width - _pointSize / 2),
      y(lastValue),
    );
    canvas.drawCircle(center, _pointSize / 2, Paint()..color = pointBorder);
    canvas.drawCircle(center, _pointSize / 2 - 2, Paint()..color = pointColor);
  }

  /// The chart's value range: the usual band with a 10 % margin, or the
  /// served values when there is no band.
  (double, double) _domain() {
    final axis = domain;
    if (axis != null) return axis;
    final from = low;
    final to = high;
    if (from != null && to != null && to > from) {
      final margin = (to - from) * 0.1;
      return (from - margin, to + margin);
    }
    var lowest = double.infinity;
    var highest = double.negativeInfinity;
    for (final value in values) {
      if (value == null) continue;
      if (value < lowest) lowest = value;
      if (value > highest) highest = value;
    }
    if (lowest == double.infinity) return (0, 1);
    final margin = math.max((highest - lowest) * 0.1, 0.5);
    return (lowest - margin, highest + margin);
  }

  @override
  bool shouldRepaint(_ExpandedChartPainter old) =>
      old.values != values ||
      old.domain != domain ||
      old.low != low ||
      old.high != high ||
      old.bandColor != bandColor ||
      old.lineColor != lineColor ||
      old.pointColor != pointColor ||
      old.pointBorder != pointBorder;
}
