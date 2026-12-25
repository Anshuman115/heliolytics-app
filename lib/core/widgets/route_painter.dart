// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';

/// The zone-coloured route on a plain background, for places that draw no map
/// tiles.
class RoutePainter extends CustomPainter {
  const RoutePainter({
    required this.drawing,
    required this.colors,
    this.inset = const EdgeInsets.all(TdSize.sp24),
    this.showMarks = true,
  });

  final RouteDrawing drawing;
  final TdColors colors;
  final EdgeInsets inset;
  final bool showMarks;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.well);
    final start = drawing.start;
    final end = drawing.end;
    if (start == null || end == null) return;
    final project = RouteProjection(
      drawing.all,
      inset.deflateRect(Offset.zero & size),
    );
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final paths = <(RouteRun, Path)>[];
    for (final run in drawing.runs) {
      final first = project(run.points.first);
      final path = Path()..moveTo(first.dx, first.dy);
      for (final point in run.points.skip(1)) {
        final at = project(point);
        path.lineTo(at.dx, at.dy);
      }
      paths.add((run, path));
    }
    Color faded(RouteRun run, Color color) =>
        run.on ? color : color.withValues(alpha: 0.25);
    // The ink outline keeps the pale zones apart from either map.
    for (final (run, path) in paths) {
      canvas.drawPath(path, stroke(faded(run, colors.ink), 7));
    }
    for (final (run, path) in paths) {
      canvas.drawPath(path, stroke(faded(run, zoneColor(colors, run.zone)), 4));
    }
    if (showMarks) {
      for (final mark in drawing.marks) {
        final at = project(mark.at);
        canvas.drawCircle(at, 9, Paint()..color = colors.ink);
        final label = TextPainter(
          text: TextSpan(
            text: '${mark.km}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwBold,
              color: colors.card,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
        label.dispose();
      }
    }
    for (final (point, fill) in [(start, colors.card), (end, colors.ac)]) {
      final at = project(point);
      canvas
        ..drawCircle(at, 6, Paint()..color = fill)
        ..drawCircle(at, 6, stroke(colors.ink, 2.5));
    }
  }

  @override
  bool shouldRepaint(RoutePainter old) =>
      old.drawing != drawing ||
      old.colors != colors ||
      old.inset != inset ||
      old.showMarks != showMarks;
}
