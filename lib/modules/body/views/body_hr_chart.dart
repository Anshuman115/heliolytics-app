// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// A smooth heart-rate line inside the OpenPencil's rounded well. The accent variant
/// is the live run; [labels] writes the window's highest and lowest values
/// beside their points.
class BodyHrChart extends StatelessWidget {
  const BodyHrChart({
    super.key,
    required this.values,
    required this.height,
    this.positions,
    this.accent = false,
    this.labels = false,
    this.maxLabel,
    this.minLabel,
    this.onTapIndex,
  });

  final List<int> values;

  /// Where each value sits across the width, from 0 to 1. Null spreads them
  /// evenly.
  final List<double>? positions;
  final double height;
  final bool accent;
  final bool labels;
  final String? maxLabel;
  final String? minLabel;

  /// Reports the sample index under a tap on the day's chart.
  final ValueChanged<int>? onTapIndex;

  int _nearest(double ratio) {
    final at = positions;
    if (at == null) return (ratio * (values.length - 1)).round();
    var best = 0;
    for (var i = 1; i < at.length; i++) {
      if ((at[i] - ratio).abs() < (at[best] - ratio).abs()) best = i;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final chart = ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rLg),
      child: ColoredBox(
        color: colors.well,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (accent)
              ColoredBox(color: colors.ac.withValues(alpha: 0.12)),
            if (values.isNotEmpty)
              CustomPaint(
                painter: _TracePainter(
                  values: values,
                  positions: positions,
                  line: accent ? colors.acx : colors.dg,
                  labelColor: colors.mut,
                  maxLabel: labels ? maxLabel : null,
                  minLabel: labels ? minLabel : null,
                ),
              ),
          ],
        ),
      ),
    );
    final onTap = onTapIndex;
    if (onTap == null) return SizedBox(height: height, child: chart);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => Semantics(
          label: BodyCopy.heartRateChart,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final width = constraints.maxWidth;
              if (width <= 0 || values.isEmpty) return;
              final ratio = (details.localPosition.dx / width).clamp(0.0, 1.0);
              onTap(_nearest(ratio));
            },
            child: chart,
          ),
        ),
      ),
    );
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter({
    required this.values,
    required this.line,
    required this.labelColor,
    this.positions,
    this.maxLabel,
    this.minLabel,
  });

  final List<int> values;
  final List<double>? positions;
  final Color line;
  final Color labelColor;
  final String? maxLabel;
  final String? minLabel;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    var low = values.first;
    var high = values.first;
    for (final value in values) {
      if (value < low) low = value;
      if (value > high) high = value;
    }
    final span = (high - low).toDouble();
    final padding = TdSize.sp6;
    final usable = size.height - padding * 2;
    Offset point(int index) {
      final at = positions;
      final x = at != null
          ? size.width * at[index]
          : values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final ratio = span == 0 ? 0.5 : (values[index] - low) / span;
      return Offset(x, padding + usable * (1 - ratio));
    }

    final path = Path();
    final points = [for (var i = 0; i < values.length; i++) point(i)];
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midX = (previous.dx + current.dx) / 2;
      path.cubicTo(midX, previous.dy, midX, current.dy, current.dx, current.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = TdSize.rBar
        ..strokeCap = StrokeCap.round
        ..color = line,
    );

    _label(canvas, size, maxLabel, points[values.indexOf(high)], above: true);
    _label(canvas, size, minLabel, points[values.indexOf(low)], above: false);
  }

  void _label(
    Canvas canvas,
    Size size,
    String? text,
    Offset at, {
    required bool above,
  }) {
    if (text == null) return;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsXs,
          fontWeight: TdWeight.fwRegular,
          color: labelColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = (at.dx + TdSize.sp4).clamp(0.0, size.width - painter.width);
    final dy = above
        ? (at.dy - painter.height - TdSize.sp2).clamp(0.0, size.height)
        : (at.dy + TdSize.sp2).clamp(0.0, size.height - painter.height);
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(_TracePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.positions != positions ||
      oldDelegate.line != line ||
      oldDelegate.maxLabel != maxLabel ||
      oldDelegate.minLabel != minLabel;
}
