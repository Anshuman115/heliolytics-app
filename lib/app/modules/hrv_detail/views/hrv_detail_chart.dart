// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/chart_bounds.dart';
import 'package:heliolytics/app/core/widgets/components/td_dashed.dart';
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
          final plot = HrvPlot(
            points: points,
            from: controller.chartFrom,
            to: controller.chartTo,
            low: controller.normalLow,
            high: controller.normalHigh,
            width: width,
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) => controller.startScrub(
              plot.fractionAt(details.localPosition.dx),
            ),
            onHorizontalDragUpdate: (details) =>
                controller.moveScrub(plot.fractionAt(details.localPosition.dx)),
            onHorizontalDragEnd: (_) => controller.endScrub(),
            onHorizontalDragCancel: controller.endScrub,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HrvLinePainter(
                      plot: plot,
                      points: points,
                      band: context.td.well,
                      line: context.td.ink,
                      last: context.td.ac,
                      showLast: !controller.scrubbing,
                    ),
                  ),
                ),
                if (controller.scrubbing) _scrub(context, plot, width),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _scrub(BuildContext context, HrvPlot plot, double width) {
    final colors = context.td;
    final at = controller.scrubAt;
    final from = controller.chartFrom;
    final to = controller.chartTo;
    if (at == null || from == null || to == null || !to.isAfter(from)) {
      return const SizedBox.shrink();
    }
    final x = plot.x(at);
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
          top: _pointTop(plot),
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
  double _pointTop(HrvPlot plot) {
    final points = controller.chart;
    if (points.isEmpty) return height / 2 - 6;
    return plot.y(controller.scrubValue ?? points.last.value) - 6;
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
        child: TdDashed(
          color: colors.dim,
          radius: TdSize.rMd,
          dash: 4,
          gap: 3,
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

/// Where the night's readings land in the chart box.
///
/// The y domain covers every reading and the usual band, so the line, the band,
/// the latest dot and the scrub point share one scale and stay inside the box.
/// The plot keeps a margin above for the scrub pill and a side margin the dot's
/// radius wide, and the time axis maps [from] to [to] across what is left.
class HrvPlot {
  HrvPlot({
    required List<HrvChartPoint> points,
    required DateTime? from,
    required DateTime? to,
    required double? low,
    required double? high,
    required this.width,
  }) : _start = from ?? (points.isEmpty ? null : points.first.at),
       _end = to ?? (points.isEmpty ? null : points.last.at),
       bandLow = low != null && high != null && high > low ? low : null,
       bandHigh = low != null && high != null && high > low ? high : null {
    final (bottom, top) = chartLineBounds(
      [for (final point in points) point.value],
      bandLow: bandLow,
      bandHigh: bandHigh,
    );
    _minY = bottom;
    _maxY = top;
  }

  /// The chart box's width.
  final double width;

  /// The usual band, or null when the day has none.
  final double? bandLow;
  final double? bandHigh;

  final DateTime? _start;
  final DateTime? _end;
  late final double _minY;
  late final double _maxY;

  /// OpenPencil's chart is 112 px tall: the scrub pill takes the top 19 px, and
  /// the bottom keeps a gap under the lowest reading.
  static const double top = 24;
  static const double bottom = HrvLineChart.height - 8;

  /// The dot's radius plus its edge, so the latest dot is never cut at the side.
  static const double inset = 6;

  double get _plotWidth => width - 2 * inset;

  /// The y of [value]; a value past the domain sits on its edge.
  double y(double value) {
    final share = (_maxY - value.clamp(_minY, _maxY)) / (_maxY - _minY);
    return top + share * (bottom - top);
  }

  /// The x of the instant [at]; the night's ends hold the first and last x.
  double x(DateTime at) {
    final start = _start;
    final end = _end;
    if (start == null || end == null || _plotWidth <= 0) return inset;
    final span = end.difference(start).inMicroseconds;
    if (span <= 0) return inset;
    final share = (at.difference(start).inMicroseconds / span).clamp(0.0, 1.0);
    return inset + share * _plotWidth;
  }

  /// The share of the night a touch at [dx] reads, the inverse of [x].
  double fractionAt(double dx) =>
      _plotWidth <= 0 ? 0 : ((dx - inset) / _plotWidth).clamp(0.0, 1.0);

  /// The rows the band covers, or null without a band.
  Rect? bandRect() {
    final low = bandLow;
    final high = bandHigh;
    if (low == null || high == null) return null;
    final bandTop = y(high);
    return Rect.fromLTRB(0, bandTop, width, y(low));
  }
}

class _HrvLinePainter extends CustomPainter {
  _HrvLinePainter({
    required this.plot,
    required this.points,
    required this.band,
    required this.line,
    required this.last,
    required this.showLast,
  });

  final HrvPlot plot;
  final List<HrvChartPoint> points;
  final Color band;
  final Color line;
  final Color last;
  final bool showLast;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final bandRect = plot.bandRect();
    if (bandRect != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bandRect, const Radius.circular(TdSize.rMd)),
        Paint()..color = band,
      );
    }
    if (points.length >= 2) {
      final path = Path();
      for (var index = 0; index < points.length; index++) {
        final point = points[index];
        final x = plot.x(point.at);
        final y = plot.y(point.value);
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
    }
    if (showLast && points.isNotEmpty) {
      final latest = points.last;
      canvas.drawCircle(
        Offset(plot.x(latest.at), plot.y(latest.value)),
        5,
        Paint()..color = last,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HrvLinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.showLast != showLast ||
      oldDelegate.plot.width != plot.width ||
      oldDelegate.plot._start != plot._start ||
      oldDelegate.plot._end != plot._end ||
      oldDelegate.plot.bandLow != plot.bandLow ||
      oldDelegate.plot.bandHigh != plot.bandHigh ||
      oldDelegate.band != band ||
      oldDelegate.line != line ||
      oldDelegate.last != last;
}
