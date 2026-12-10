import 'package:flutter/material.dart';
import 'package:heliolytics/app/core/widgets/canvas_text.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/health/sleep/sleep_colors.dart';

class SleepHypnogramPainter extends CustomPainter {
  SleepHypnogramPainter({
    required this.stages,
    required this.t0,
    required this.spanMs,
  });

  final List<SleepStagePoint> stages;
  final DateTime t0;
  final int spanMs;

  static const _bands = [
    SleepStageKind.awake,
    SleepStageKind.rem,
    SleepStageKind.light,
    SleepStageKind.deep,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 52.0;
    const padR = 8.0;
    const padT = 8.0;
    const padB = 8.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    if (plotW <= 0 || plotH <= 0) return;

    final grid = Paint()
      ..color = const Color(0x16FFFFFF)
      ..strokeWidth = 1;
    final labelStyle = TextStyle(
      color: Colors.white.withValues(alpha: 0.5),
      fontSize: 10,
    );
    final rowH = plotH / _bands.length;
    for (var index = 0; index < _bands.length; index++) {
      final y = padT + rowH * (index + 0.5);
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), grid);
      paintCanvasText(canvas, _bands[index].label, Offset(4, y - 6), labelStyle);
    }

    double xFor(DateTime time) =>
        padL + plotW * time.difference(t0).inMilliseconds / spanMs;
    double yFor(int band) => padT + rowH * (band + 0.5);
    final baseline = padT + plotH;
    for (final stage in stages) {
      final y = yFor(stage.kind.bandIndex);
      final x0 = xFor(stage.start);
      final x1 = xFor(stage.end);
      final path = Path()
        ..moveTo(x0, baseline)
        ..lineTo(x0, y)
        ..lineTo(x1, y)
        ..lineTo(x1, baseline)
        ..close();
      final color = stage.kind.color;
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.30),
              color.withValues(alpha: 0.02),
            ],
          ).createShader(Rect.fromLTRB(x0, padT, x1, baseline)),
      );
      canvas.drawLine(
        Offset(x0, y),
        Offset(x1, y),
        Paint()
          ..color = color
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }


  @override
  bool shouldRepaint(covariant SleepHypnogramPainter oldDelegate) =>
      oldDelegate.stages != stages || oldDelegate.t0 != t0;
}
