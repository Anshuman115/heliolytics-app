// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';

/// The night's HRV line: the usual band behind it, the line, its latest dot and,
/// while a finger is on it, the scrub line with its time pill.
class HrvLineChart extends StatelessWidget {
  const HrvLineChart({super.key, required this.controller});

  final HrvDetailController controller;

  static const double height = 112;

  /// The line keeps its element while the scrub adds and removes its overlay.
  static const ValueKey<String> viewKey = ValueKey('hrv-line-chart');

  @override
  Widget build(BuildContext context) {
    final points = controller.chart;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) =>
                controller.startScrub(_fraction(details.localPosition.dx, width)),
            onHorizontalDragUpdate: (details) =>
                controller.moveScrub(_fraction(details.localPosition.dx, width)),
            onHorizontalDragEnd: (_) => controller.endScrub(),
            onHorizontalDragCancel: controller.endScrub,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HrvLinePainter(
                      points: points,
                      from: controller.chartFrom,
                      to: controller.chartTo,
                      low: controller.normalLow,
                      high: controller.normalHigh,
                      band: context.td.well,
                      line: context.td.ink,
                      last: context.td.ac,
                      showLast: !controller.scrubbing,
                    ),
                  ),
                ),
                if (controller.scrubbing) _scrub(context, width),
              ],
            ),
          );
        },
      ),
    );
  }

  static double _fraction(double dx, double width) =>
      width <= 0 ? 0 : (dx / width).clamp(0.0, 1.0);

  Widget _scrub(BuildContext context, double width) {
    final colors = context.td;
    final at = controller.scrubAt;
    final from = controller.chartFrom;
    final to = controller.chartTo;
    if (at == null || from == null || to == null || !to.isAfter(from)) {
      return const SizedBox.shrink();
    }
    final span = to.difference(from).inMicroseconds;
    if (span <= 0) return const SizedBox.shrink();
    final fraction =
        (at.difference(from).inMicroseconds / span).clamp(0.0, 1.0);
    final x = width * fraction;
    final label = formatChartTime(at);
    const pillWidth = 44.0;
    final pillLeft = (x - pillWidth / 2).clamp(0.0, width - pillWidth);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: x - 1,
          top: TdSize.sp22,
          height: height - TdSize.sp22,
          width: 2,
          child: ColoredBox(color: colors.ink),
        ),
        Positioned(
          left: x - 6,
          top: _pointTop(),
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: colors.ac,
              shape: BoxShape.circle,
              border: Border.all(color: colors.ink, width: 1),
            ),
          ),
        ),
        Positioned(
          left: pillLeft,
          top: 0,
          width: pillWidth,
          child: Container(
            height: 19,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ink,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwBold,
                color: colors.bg,
                height: 13 / TdSize.fsXs,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The scrub point sits on the line at the value under the finger.
  double _pointTop() {
    final points = controller.chart;
    if (points.isEmpty) return height / 2;
    final read = controller.scrubValue ?? points.last.value;
    final low = controller.normalLow;
    final high = controller.normalHigh;
    double y;
    if (low == null || high == null || high <= low) {
      final values = [for (final point in points) point.value];
      var min = values.first;
      var max = values.first;
      for (final value in values) {
        if (value < min) min = value;
        if (value > max) max = value;
      }
      final span = max - min;
      y = span < 1
          ? _HrvLinePainter._bandTop + _HrvLinePainter._bandHeight / 2
          : _HrvLinePainter._bandTop +
                _HrvLinePainter._bandHeight -
                (read - min) / span * _HrvLinePainter._bandHeight;
    } else {
      y = _HrvLinePainter._bandTop +
          _HrvLinePainter._bandHeight -
          (read - low) / (high - low) * _HrvLinePainter._bandHeight;
    }
    return y - 6;
  }
}

/// The open dashed box that stands in for a night with nothing to draw.
class HrvMissingChart extends StatelessWidget {
  const HrvMissingChart({
    super.key,
    required this.icon,
    required this.label,
    this.muted = false,
  });

  final IconData icon;
  final String label;

  /// Dims the whole box, as the failed day draws it.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Opacity(
      opacity: muted ? 0.8 : 1,
      child: SizedBox(
        height: HrvLineChart.height,
        child: CustomPaint(
          painter: _DashedBoxPainter(color: colors.dim),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp6,
            children: [
              Icon(icon, size: 20, color: colors.dim),
              Text(
                label,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  _DashedBoxPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(TdSize.rMd),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 4.0;
      const gap = 3.0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _HrvLinePainter extends CustomPainter {
  _HrvLinePainter({
    required this.points,
    required this.from,
    required this.to,
    required this.low,
    required this.high,
    required this.band,
    required this.line,
    required this.last,
    required this.showLast,
  });

  final List<HrvChartPoint> points;
  final DateTime? from;
  final DateTime? to;
  final double? low;
  final double? high;
  final Color band;
  final Color line;
  final Color last;
  final bool showLast;

  /// OpenPencil's band sits 30 px down a 112 px chart and is 38 px tall; the line uses
  /// the same scale as the band, so a reading above the band draws above it.
  static const double _bandTop = 30;
  static const double _bandHeight = 38;

  double _y(double value) {
    final low = this.low;
    final high = this.high;
    if (low == null || high == null || high <= low) {
      final values = [for (final point in points) point.value];
      if (values.isEmpty) return _bandTop;
      var min = values.first;
      var max = values.first;
      for (final value in values) {
        if (value < min) min = value;
        if (value > max) max = value;
      }
      if (max - min < 1) return _bandTop + _bandHeight / 2;
      return _bandTop +
          _bandHeight -
          (value - min) / (max - min) * _bandHeight;
    }
    return _bandTop + _bandHeight - (value - low) / (high - low) * _bandHeight;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bandLow = low;
    final bandHigh = high;
    if (bandLow != null && bandHigh != null && bandHigh > bandLow) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, _bandTop, size.width, _bandHeight),
          const Radius.circular(TdSize.rMd),
        ),
        Paint()..color = band,
      );
    }
    if (points.length < 2) return;
    final start = from ?? points.first.at;
    final end = to ?? points.last.at;
    final span = end.difference(start).inMicroseconds;
    if (span <= 0) return;
    final path = Path();
    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      final x = size.width *
          (point.at.difference(start).inMicroseconds / span).clamp(0.0, 1.0);
      final y = _y(point.value);
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (showLast) {
      canvas.drawCircle(
        Offset(size.width, _y(points.last.value)),
        5,
        Paint()..color = last,
      );
    }
  }

  @override
  bool shouldRepaint(_HrvLinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.showLast != showLast ||
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.low != low ||
      oldDelegate.high != high ||
      oldDelegate.band != band ||
      oldDelegate.line != line ||
      oldDelegate.last != last;
}
