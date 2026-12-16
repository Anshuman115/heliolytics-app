// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_edit_copy.dart';

/// The 168 px bar OpenPencil draws on Sleep times: the window, the kept range, the
/// night's heart rate line, and the two handles with their grips and time
/// bubbles.
class SleepTrimBar extends StatelessWidget {
  const SleepTrimBar({super.key, required this.controller});

  final AdjustSleepController controller;

  static const double height = 168;
  static const double _barWidth = 4;
  static const double _gripWidth = 20;
  static const double _gripHeight = 36;
  static const double _activeGrip = 26;
  static const double _activeGripHeight = 46;
  static const double _bubbleHeight = 23;
  static const double _bubblePadding = 9;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final start = _fraction(controller.startMin);
    final end = _fraction(controller.endMin);
    final startMoved = controller.startMin != controller.strapStartMin;
    final endMoved = controller.endMin != controller.strapEndMin;
    final showStart =
        state == AdjustSleepPageState.napTrim ||
        state == AdjustSleepPageState.invalidTimes ||
        (state == AdjustSleepPageState.trimming && startMoved);
    final showEnd =
        state == AdjustSleepPageState.napTrim ||
        state == AdjustSleepPageState.invalidTimes ||
        (state == AdjustSleepPageState.trimming && endMoved);
    final activeStart =
        state == AdjustSleepPageState.trimming && startMoved && !endMoved;
    final activeEnd =
        state == AdjustSleepPageState.invalidTimes ||
        (state == AdjustSleepPageState.trimming && endMoved);
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rXl),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _TrimPainter(
                  window: colors.well,
                  kept: colors.ac.withValues(alpha: 0.28),
                  dim: colors.dim,
                  ink: colors.ink,
                  from: start,
                  to: end,
                  points: _points(),
                ),
              ),
            ),
            _handle(
              colors: colors,
              at: start,
              clock: controller.startClockMin,
              showBubble: showStart,
              active: activeStart,
              bubbleAccent: activeStart,
            ),
            _handle(
              colors: colors,
              at: end,
              clock: controller.endClockMin,
              showBubble: showEnd,
              active: activeEnd,
              bubbleAccent: activeEnd,
            ),
          ],
        ),
      ),
    );
  }

  double _fraction(int minutes) {
    final start = controller.axisStartMin;
    final end = controller.axisEndMin;
    if (start == null || end == null || end <= start) return 0;
    return ((minutes - start) / (end - start)).clamp(0.0, 1.0);
  }

  /// The heart rate samples as offsets: x is the axis share, y the bpm share
  /// of the night's own range.
  List<Offset> _points() {
    final samples = controller.heartRate;
    if (samples.length < 2) return const [];
    final start = controller.axisStartMin;
    final end = controller.axisEndMin;
    if (start == null || end == null || end <= start) return const [];
    var low = samples.first.bpm;
    var high = samples.first.bpm;
    for (final sample in samples) {
      if (sample.bpm < low) low = sample.bpm;
      if (sample.bpm > high) high = sample.bpm;
    }
    final span = (high - low).clamp(1, 10000);
    final points = <Offset>[];
    for (final sample in samples) {
      final minute = controller.minuteOnAxis(sample.sampledAt);
      if (minute == null) continue;
      final x = ((minute - start) / (end - start)).clamp(0.0, 1.0);
      final y = 0.1 + 0.8 * (1 - (sample.bpm - low) / span);
      points.add(Offset(x, y));
    }
    return points;
  }

  Widget _handle({
    required TdColors colors,
    required double at,
    required int clock,
    required bool showBubble,
    required bool active,
    required bool bubbleAccent,
  }) {
    final x = 2 * at - 1;
    final grip = active ? _activeGrip : _gripWidth;
    final gripHeight = active ? _activeGripHeight : _gripHeight;
    return Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment(x, 0),
          child: Container(
            width: _barWidth,
            height: height,
            decoration: BoxDecoration(
              color: colors.ink,
              borderRadius: BorderRadius.circular(TdSize.rBar),
            ),
          ),
        ),
        Align(
          alignment: Alignment(x, 0),
          child: Container(
            width: grip,
            height: gripHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ink,
              borderRadius: BorderRadius.circular(
                active ? TdSize.rToggle : TdSize.rMd,
              ),
              border: active ? Border.all(color: colors.ac, width: 2) : null,
            ),
            child: Icon(
              TdIcons.gripVertical,
              size: active ? 16 : 14,
              color: colors.ac,
            ),
          ),
        ),
        if (showBubble)
          Align(
            alignment: Alignment(x, -0.79),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: _bubbleHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: _bubblePadding,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bubbleAccent ? colors.ac : colors.ink,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Text(
                    SleepEditCopy.clock(clock),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwSemibold,
                      height: 15 / TdSize.fsSm,
                      color: bubbleAccent ? colors.onac : colors.bg,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TrimPainter extends CustomPainter {
  const _TrimPainter({
    required this.window,
    required this.kept,
    required this.dim,
    required this.ink,
    required this.from,
    required this.to,
    required this.points,
  });

  final Color window;
  final Color kept;
  final Color dim;
  final Color ink;
  final double from;
  final double to;
  final List<Offset> points;

  static const double _stroke = 1.5;

  /// The line keeps clear of the bar's top and bottom edges.
  static const double _top = 0.02;
  static const double _bottom = 0.98;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = window);
    final left = from * size.width;
    final right = to * size.width;
    if (right > left) {
      canvas.drawRect(
        Rect.fromLTRB(left, 0, right, size.height),
        Paint()..color = kept,
      );
    }
    if (points.length < 2) return;
    final path = _path(size);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, stroke..color = dim);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, 0, right, size.height));
    canvas.drawPath(path, stroke..color = ink);
    canvas.restore();
  }

  Path _path(Size size) {
    final path = Path();
    final first = points.first;
    path.moveTo(
      first.dx * size.width,
      (first.dy.clamp(_top, _bottom)) * size.height,
    );
    for (final point in points.skip(1)) {
      path.lineTo(
        point.dx * size.width,
        point.dy.clamp(_top, _bottom) * size.height,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(_TrimPainter old) =>
      old.from != from ||
      old.to != to ||
      old.points != points ||
      old.window != window ||
      old.kept != kept ||
      old.dim != dim ||
      old.ink != ink;
}
