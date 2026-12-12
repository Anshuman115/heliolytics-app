// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';

/// One day's ring: the accent ring when the day reached its goal, an ink arc
/// for the share of the goal a recorded day reached, and a dotted track for a
/// day without a reading.
class WeekRing extends StatelessWidget {
  const WeekRing({super.key, required this.size, required this.day, this.goal});

  final double size;

  /// The day the ring draws; null draws the dotted track.
  final WeekSummaryDay? day;

  /// The step goal the arc compares against; null draws a full ink ring.
  final int? goal;

  /// The ring's stroke, 3 px on both the row's 26 px rings and the day by day
  /// list's 30 px rings.
  static const double stroke = 3;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final drawn = day;
    if (drawn == null || !drawn.recorded) {
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _DottedRingPainter(colors.df)),
      );
    }
    final steps = drawn.steps;
    final met = drawn.goalMet ?? _reached(steps);
    final fraction = met ? 1.0 : _fraction(steps);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(
          track: colors.well,
          fill: met ? colors.ac : colors.ink,
          fraction: fraction,
        ),
      ),
    );
  }

  bool _reached(int? steps) {
    final target = goal;
    if (target == null || target <= 0 || steps == null) return false;
    return steps >= target;
  }

  double _fraction(int? steps) {
    final target = goal;
    if (target == null || target <= 0 || steps == null) return 1;
    return (steps / target).clamp(0.0, 1.0);
  }
}

/// The day's well track with the day's share of the goal drawn over it from
/// twelve o'clock.
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.track,
    required this.fill,
    required this.fraction,
  });

  final Color track;
  final Color fill;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, size.shortestSide / 2, Paint()..color = track);
    if (fraction <= 0) return;
    final radius = (size.shortestSide - WeekRing.stroke) / 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = WeekRing.stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.track != track || old.fill != fill || old.fraction != fraction;
}

/// The day without a reading: twelve short dashes on the ring's edge.
class _DottedRingPainter extends CustomPainter {
  const _DottedRingPainter(this.color);

  final Color color;

  static const int _dashes = 12;
  static const double _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const segment = 2 * math.pi / _dashes;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < _dashes; index++) {
      canvas.drawArc(rect, index * segment, segment / 2, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DottedRingPainter old) => old.color != color;
}
