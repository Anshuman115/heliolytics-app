// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_signal.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The day's battery curve over the night's asleep band, with the three
/// signal tiles Pen puts under it.
class EnergyCurveCard extends StatelessWidget {
  const EnergyCurveCard({
    super.key,
    required this.series,
    this.asleep,
    this.recharged,
    this.drained,
    this.waking,
    this.onTap,
  });

  final List<EnergyPoint> series;

  /// The asleep span of the day, in minutes from IST midnight.
  final ({int from, int to})? asleep;

  final int? recharged;
  final int? drained;
  final int? waking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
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
              children: [
                Text(
                  HealthMetricsCopy.chartToday,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                _Key(color: td.well, label: HealthMetricsCopy.asleep),
                const SizedBox(width: TdSize.sp10),
                _Key(color: td.ink, label: HealthMetricsCopy.energy),
              ],
            ),
            SizedBox(
              height: 100,
              child: CustomPaint(
                painter: _CurvePainter(
                  series: series,
                  asleep: asleep,
                  line: td.line,
                  band: td.well,
                  curve: td.ink,
                  pointFill: td.ac,
                  pointStroke: td.ink,
                ),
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
            Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdSignal(
                    label: HealthMetricsCopy.recharged,
                    value: recharged == null
                        ? null
                        : HealthMetricsCopy.signed(recharged!),
                  ),
                ),
                Expanded(
                  child: TdSignal(
                    label: HealthMetricsCopy.drained,
                    value: drained == null
                        ? null
                        : HealthMetricsCopy.signedDown(drained!),
                  ),
                ),
                Expanded(
                  child: TdSignal(
                    label: HealthMetricsCopy.atWaking,
                    value: waking?.toString(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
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
            color: td.mut,
          ),
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.series,
    required this.asleep,
    required this.line,
    required this.band,
    required this.curve,
    required this.pointFill,
    required this.pointStroke,
  });

  final List<EnergyPoint> series;
  final ({int from, int to})? asleep;
  final Color line;
  final Color band;
  final Color curve;
  final Color pointFill;
  final Color pointStroke;

  static const double _minutesInDay = 24 * 60;

  @override
  void paint(Canvas canvas, Size size) {
    final bandSpan = asleep;
    if (bandSpan != null) {
      final from = size.width * bandSpan.from / _minutesInDay;
      final to = size.width * bandSpan.to / _minutesInDay;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(from, 0, to, size.height),
          const Radius.circular(TdSize.rMd),
        ),
        Paint()..color = band,
      );
    }
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );
    if (series.length < 2) return;
    final path = Path();
    for (var index = 0; index < series.length; index++) {
      final point = _at(series[index], size);
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = curve
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final last = _at(series.last, size);
    canvas.drawCircle(
      last,
      6,
      Paint()..color = pointFill,
    );
    canvas.drawCircle(
      last,
      6,
      Paint()
        ..color = pointStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  Offset _at(EnergyPoint point, Size size) {
    final wall = istWallClock(point.ts);
    final minutes = wall.hour * 60 + wall.minute;
    final value = point.value.clamp(0, 100);
    return Offset(
      size.width * minutes / _minutesInDay,
      size.height * (1 - value / 100),
    );
  }

  @override
  bool shouldRepaint(_CurvePainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.asleep != asleep ||
      oldDelegate.line != line ||
      oldDelegate.band != band ||
      oldDelegate.curve != curve ||
      oldDelegate.pointFill != pointFill ||
      oldDelegate.pointStroke != pointStroke;
}
