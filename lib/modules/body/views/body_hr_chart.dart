// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';

/// A smooth heart-rate line inside the OpenPencil's rounded well. The accent variant
/// is the live run; [maxLabel] and [minLabel] write the window's highest and
/// lowest values beside their points.
class BodyHrChart extends StatefulWidget {
  const BodyHrChart({
    super.key,
    required this.values,
    required this.height,
    required this.summary,
    this.positions,
    this.maxStep = double.infinity,
    this.accent = false,
    this.maxLabel,
    this.minLabel,
    this.onTapIndex,
    this.readingAt,
    this.stepBy = 0,
  });

  final List<int> values;

  /// What a screen reader says for the whole line.
  final String summary;

  /// Where each value sits across the width, from 0 to 1. Null spreads them
  /// evenly.
  final List<double>? positions;

  /// The widest step in [positions] the line may join; a wider one stays
  /// blank.
  final double maxStep;
  final double height;
  final bool accent;
  final String? maxLabel;
  final String? minLabel;

  /// Reports the sample index under a tap on the day's chart.
  final ValueChanged<int>? onTapIndex;

  /// The time and value of one sample, spoken as a screen reader steps
  /// through a chart that takes taps.
  final String Function(int index)? readingAt;

  /// The least distance in [positions] between two spoken readings.
  final double stepBy;

  @override
  State<BodyHrChart> createState() => _BodyHrChartState();
}

class _BodyHrChartState extends State<BodyHrChart> {
  /// The reading the screen reader stands on; null is the last one.
  int? _spoken;

  @override
  void didUpdateWidget(BodyHrChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.values.length != widget.values.length) _spoken = null;
  }

  double _positionOf(int index) =>
      widget.positions?[index] ??
      (widget.values.length < 2 ? 0.5 : index / (widget.values.length - 1));

  int _nearest(double ratio) {
    var best = 0;
    for (var i = 1; i < widget.values.length; i++) {
      if ((_positionOf(i) - ratio).abs() < (_positionOf(best) - ratio).abs()) {
        best = i;
      }
    }
    return best;
  }

  /// The next measured reading in [direction], or null at the end.
  int? _stepFrom(int index, int direction) {
    int? found;
    for (
      var i = index + direction;
      i >= 0 && i < widget.values.length;
      i += direction
    ) {
      found = i;
      if ((_positionOf(i) - _positionOf(index)).abs() >= widget.stepBy) break;
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final values = widget.values;
    final chart = SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rLg),
        child: ColoredBox(
          color: colors.well,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (widget.accent)
                ColoredBox(color: colors.ac.withValues(alpha: 0.12)),
              if (values.isNotEmpty)
                CustomPaint(
                  painter: _TracePainter(
                    values: values,
                    positions: widget.positions,
                    maxStep: widget.maxStep,
                    line: widget.accent ? colors.acx : colors.dg,
                    labelColor: colors.mut,
                    scaler: MediaQuery.textScalerOf(context),
                    maxLabel: widget.maxLabel,
                    minLabel: widget.minLabel,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final onTap = widget.onTapIndex;
    if (onTap == null || values.isEmpty) {
      return ChartSummary(label: widget.summary, child: chart);
    }
    final at = _spoken ?? values.length - 1;
    final next = _stepFrom(at, 1);
    final previous = _stepFrom(at, -1);
    final read = widget.readingAt;
    return Semantics(
      container: true,
      label: widget.summary,
      value: read?.call(at),
      increasedValue: read != null && next != null ? read(next) : null,
      decreasedValue: read != null && previous != null ? read(previous) : null,
      onIncrease: read == null || next == null
          ? null
          : () => setState(() => _spoken = next),
      onDecrease: read == null || previous == null
          ? null
          : () => setState(() => _spoken = previous),
      onTap: () => onTap(at),
      onTapHint: BodyCopy.openSeconds,
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) {
              final width = constraints.maxWidth;
              if (width <= 0) return;
              onTap(
                _nearest((details.localPosition.dx / width).clamp(0.0, 1.0)),
              );
            },
            child: ExcludeSemantics(child: chart),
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
    required this.maxStep,
    required this.scaler,
    this.positions,
    this.maxLabel,
    this.minLabel,
  });

  static const double _dotRadius = 2;

  /// Keeps a lone dot clear of the well's rounded corners.
  static const double _dotInset = TdSize.sp6;

  final List<int> values;
  final List<double>? positions;
  final double maxStep;
  final Color line;
  final Color labelColor;
  final TextScaler scaler;
  final String? maxLabel;
  final String? minLabel;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    var lowAt = 0;
    var highAt = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] < values[lowAt]) lowAt = i;
      if (values[i] > values[highAt]) highAt = i;
    }
    final low = values[lowAt];
    final span = values[highAt] - low;
    const padding = TdSize.sp6;
    final usable = size.height - padding * 2;
    final at = positions;
    Offset point(int index) {
      final x = at != null
          ? size.width * at[index]
          : values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final ratio = span == 0 ? 0.5 : (values[index] - low) / span;
      return Offset(x, padding + usable * (1 - ratio));
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = TdSize.rBar
      ..strokeCap = StrokeCap.round
      ..color = line;
    final dot = Paint()..color = line;
    final path = Path();
    for (final (first, last) in chartRuns(
      values.length,
      x: (index) => at == null ? index.toDouble() : at[index],
      maxStep: maxStep,
    )) {
      var previous = point(first);
      if (first == last) {
        final x = previous.dx.clamp(_dotInset, size.width - _dotInset);
        canvas.drawCircle(Offset(x, previous.dy), _dotRadius, dot);
        continue;
      }
      path.moveTo(previous.dx, previous.dy);
      for (var i = first + 1; i <= last; i++) {
        final current = point(i);
        final midX = (previous.dx + current.dx) / 2;
        path.cubicTo(
          midX,
          previous.dy,
          midX,
          current.dy,
          current.dx,
          current.dy,
        );
        previous = current;
      }
    }
    canvas.drawPath(path, stroke);

    _label(canvas, size, maxLabel, point(highAt), above: true);
    _label(canvas, size, minLabel, point(lowAt), above: false);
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
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final dx = (at.dx.clamp(_dotInset, size.width) + TdSize.sp4).clamp(
      0.0,
      size.width - painter.width,
    );
    final dy = above
        ? (at.dy - painter.height - TdSize.sp2).clamp(0.0, size.height)
        : (at.dy + TdSize.sp2).clamp(0.0, size.height - painter.height);
    painter.paint(canvas, Offset(dx, dy));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_TracePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.positions != positions ||
      oldDelegate.maxStep != maxStep ||
      oldDelegate.line != line ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.scaler != scaler ||
      oldDelegate.maxLabel != maxLabel ||
      oldDelegate.minLabel != minLabel;
}
