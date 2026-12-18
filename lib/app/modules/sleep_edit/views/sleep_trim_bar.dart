// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_edit_copy.dart';

/// The 168 px bar OpenPencil draws on Sleep times: the window, the kept range, the
/// night's heart rate line, and the two handles with their grips and time
/// bubbles.
///
/// A handle drags sideways. The move is measured from where the drag began, in
/// minutes of the padded axis, and snaps in the stepper's five minute steps
/// from the handle's own value, so touching a handle never moves it and a drag
/// lands on the times the stepper buttons reach. The controller clamps the
/// result to the strap's times.
class SleepTrimBar extends StatefulWidget {
  const SleepTrimBar({super.key, required this.controller});

  final AdjustSleepController controller;

  @override
  State<SleepTrimBar> createState() => _SleepTrimBarState();

  static const double height = 168;
  static const double _barWidth = 4;
  static const double _gripWidth = 20;
  static const double _gripHeight = 36;
  static const double _activeGrip = 26;
  static const double _activeGripHeight = 46;
  static const double _bubbleHeight = 23;
  static const double _bubblePadding = 9;

  /// How far a touch may land from a handle's grip and still grab it, so the
  /// target is 48 px wide on both sides of the grip's centre.
  static const double _hitRadius = 24;
}

enum _TrimHandle { start, end }

class _SleepTrimBarState extends State<SleepTrimBar> {
  AdjustSleepController get controller => widget.controller;

  /// The handles the last touch landed on; two when they sit on each other.
  List<_TrimHandle> _grabbed = const [];

  /// The handle the drag moves; null until a drag over two stacked handles has
  /// a direction.
  _TrimHandle? _dragging;

  /// Where the dragged handle stood when the drag began, in axis minutes.
  int _origin = 0;

  /// How far the drag has moved sideways, in pixels.
  double _travel = 0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: SleepTrimBar.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (details) =>
                _grab(details.localPosition.dx, width),
            onHorizontalDragStart: (_) => _begin(),
            onHorizontalDragUpdate: (details) => _move(details.delta.dx, width),
            onHorizontalDragEnd: (_) => _release(),
            onHorizontalDragCancel: _release,
            child: Obx(() => _bar(context)),
          );
        },
      ),
    );
  }

  bool get _editable =>
      controller.status.value == LoadStatus.ready && !controller.saving.value;

  /// The pixel a handle's grip is centred on, for hit testing. The grip is
  /// laid out inside the bar's width, so its own width sets the travel.
  double _centre(int minutes, double width) =>
      (width - SleepTrimBar._gripWidth) * _fraction(minutes) +
      SleepTrimBar._gripWidth / 2;

  void _grab(double x, double width) {
    _grabbed = const [];
    _dragging = null;
    if (!_editable) return;
    final fromStart = (x - _centre(controller.startMin, width)).abs();
    final fromEnd = (x - _centre(controller.endMin, width)).abs();
    final startHit = fromStart <= SleepTrimBar._hitRadius;
    final endHit = fromEnd <= SleepTrimBar._hitRadius;
    if (startHit && endHit) {
      _grabbed = (fromStart - fromEnd).abs() < 1
          ? const [_TrimHandle.start, _TrimHandle.end]
          : [fromStart < fromEnd ? _TrimHandle.start : _TrimHandle.end];
    } else if (startHit) {
      _grabbed = const [_TrimHandle.start];
    } else if (endHit) {
      _grabbed = const [_TrimHandle.end];
    }
  }

  void _begin() {
    _travel = 0;
    if (_grabbed.length == 1) _pick(_grabbed.single);
  }

  void _pick(_TrimHandle handle) {
    _dragging = handle;
    _origin = handle == _TrimHandle.start
        ? controller.startMin
        : controller.endMin;
  }

  void _move(double dx, double width) {
    if (_grabbed.isEmpty || !_editable || width <= 0) return;
    final from = controller.axisStartMin;
    final to = controller.axisEndMin;
    if (from == null || to == null || to <= from) return;
    _travel += dx;
    if (_dragging == null) {
      if (_travel == 0) return;
      _pick(_travel < 0 ? _TrimHandle.start : _TrimHandle.end);
    }
    const step = AdjustSleepController.stepMin;
    final minutes = _travel * (to - from) / width;
    final target = _origin + (minutes / step).round() * step;
    if (_dragging == _TrimHandle.start) {
      if (target != controller.startMin) controller.setStart(target);
    } else if (target != controller.endMin) {
      controller.setEnd(target);
    }
  }

  void _release() {
    _grabbed = const [];
    _dragging = null;
    _travel = 0;
  }

  Widget _bar(BuildContext context) {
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
      height: SleepTrimBar.height,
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
    final grip = active ? SleepTrimBar._activeGrip : SleepTrimBar._gripWidth;
    final gripHeight = active
        ? SleepTrimBar._activeGripHeight
        : SleepTrimBar._gripHeight;
    return Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment(x, 0),
          child: Container(
            width: SleepTrimBar._barWidth,
            height: SleepTrimBar.height,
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
                  height: SleepTrimBar._bubbleHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: SleepTrimBar._bubblePadding,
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
