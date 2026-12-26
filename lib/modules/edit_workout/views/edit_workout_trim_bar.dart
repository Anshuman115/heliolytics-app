// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_time_picker.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_copy.dart';

/// The 100 px bar OpenPencil draws on Edit workout: heart-rate bars, the kept
/// range border, the two handles with their time labels and bubbles, and the
/// scrub readout's active handle.
///
/// A handle drags sideways in one minute steps from its own value, clamped by
/// the controller inside the axis and never across the other handle. A screen
/// reader moves it by the same step. The suggested state draws the bars and no
/// handles.
class EditWorkoutTrimBar extends StatefulWidget {
  const EditWorkoutTrimBar({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  State<EditWorkoutTrimBar> createState() => _EditWorkoutTrimBarState();

  static const double height = 100;
  static const double _handleWidth = 12;
  static const double _activeHandleWidth = 16;
  static const double _handleTop = 20;
  static const double _handleHeight = 80;
  static const double _hitRadius = 24;
  static const double _labelTop = 3;
  static const double _labelWidth = 40;
  static const double _bubbleWidth = 52;
  static const double _bubbleHeight = 20;
  static const double _sideInset = 14;
  static const Duration _step = Duration(minutes: 1);
}

class _EditWorkoutTrimBarState extends State<EditWorkoutTrimBar> {
  EditWorkoutController get controller => widget.controller;

  EditWorkoutHandle? _handle;
  DateTime? _origin;
  double _travel = 0;

  bool get _hasHandles =>
      controller.mode == EditWorkoutMode.trim ||
      controller.mode == EditWorkoutMode.add;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: EditWorkoutTrimBar.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          if (!_hasHandles) return _bar(context, width);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (details) =>
                _grab(details.localPosition, width),
            onHorizontalDragStart: (_) => _begin(),
            onHorizontalDragUpdate: (details) => _move(details.delta.dx, width),
            onHorizontalDragEnd: (_) => _release(),
            onHorizontalDragCancel: _release,
            child: Obx(() => _bar(context, width)),
          );
        },
      ),
    );
  }

  double _fraction(DateTime? at, DateTime? from, DateTime? to) {
    if (at == null || from == null || to == null || !to.isAfter(from)) {
      return 0;
    }
    final span = to.difference(from).inMilliseconds;
    if (span <= 0) return 0;
    return (at.difference(from).inMilliseconds / span).clamp(0.0, 1.0);
  }

  double _centre(
    DateTime? at,
    DateTime? from,
    DateTime? to,
    double width,
  ) {
    const inset = EditWorkoutTrimBar._sideInset;
    final travel = math.max(0.0, width - inset * 2);
    return inset + _fraction(at, from, to) * travel;
  }

  /// True when the handles' time labels open a time picker.
  bool get _picksTimes => controller.mode == EditWorkoutMode.add;

  Future<void> _pickTime(EditWorkoutHandle handle) async {
    if (!controller.editable) return;
    final at = handle == EditWorkoutHandle.start
        ? controller.start.value
        : controller.end.value;
    if (at == null) return;
    final picked = await showTdTimePicker(
      context,
      TimeOfDay.fromDateTime(istWallClock(at)),
    );
    if (picked == null || !mounted) return;
    controller.setTime(handle, hour: picked.hour, minute: picked.minute);
  }

  void _grab(Offset at, double width) {
    _handle = null;
    _origin = null;
    _travel = 0;
    if (!controller.editable) return;
    // A touch on a time label is a tap for the picker, not a drag.
    if (_picksTimes && at.dy < EditWorkoutTrimBar._handleTop) return;
    final x = at.dx;
    final from = controller.axisStart.value;
    final to = controller.axisEnd.value;
    final start = controller.start.value;
    final end = controller.end.value;
    if (from == null || to == null || start == null || end == null) return;
    final fromStart = (x - _centre(start, from, to, width)).abs();
    final fromEnd = (x - _centre(end, from, to, width)).abs();
    final startHit = fromStart <= EditWorkoutTrimBar._hitRadius;
    final endHit = fromEnd <= EditWorkoutTrimBar._hitRadius;
    if (!startHit && !endHit) return;
    final picked = startHit && (!endHit || fromStart <= fromEnd)
        ? EditWorkoutHandle.start
        : EditWorkoutHandle.end;
    _handle = picked;
    controller.beginDrag(picked);
  }

  void _begin() {
    _travel = 0;
    final handle = _handle;
    if (handle == null) return;
    _origin = handle == EditWorkoutHandle.start
        ? controller.start.value
        : controller.end.value;
    controller.beginDrag(handle);
  }

  void _move(double dx, double width) {
    final handle = _handle;
    final origin = _origin;
    if (handle == null || origin == null || !controller.editable || width <= 0) {
      return;
    }
    final from = controller.axisStart.value;
    final to = controller.axisEnd.value;
    if (from == null || to == null || !to.isAfter(from)) return;
    _travel += dx;
    final axisMinutes = to.difference(from).inMilliseconds / 60000;
    final travel = math.max(
      1.0,
      width - EditWorkoutTrimBar._sideInset * 2,
    );
    final deltaMin = (_travel * axisMinutes / travel).round();
    final candidate = origin.add(Duration(minutes: deltaMin));
    if (handle == EditWorkoutHandle.start) {
      controller.setStart(candidate);
    } else {
      controller.setEnd(candidate);
    }
  }

  void _release() {
    _handle = null;
    _origin = null;
    _travel = 0;
    controller.endDrag();
  }

  Widget _bar(BuildContext context, double width) {
    final colors = context.td;
    final from = controller.axisStart.value;
    final to = controller.axisEnd.value;
    final start = controller.start.value;
    final end = controller.end.value;
    final active = controller.dragging.value;
    final handles = <EditWorkoutHandle>[EditWorkoutHandle.start, EditWorkoutHandle.end]
      ..sort((a, b) => (a == active ? 1 : 0).compareTo(b == active ? 1 : 0));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _EditTrimPainter(
              bars: controller.bars,
              start: start,
              end: end,
              from: from,
              to: to,
              showKept: _hasHandles,
              dl: colors.dl,
              dim: colors.dim,
              mut: colors.mut,
              dg: colors.dg,
            ),
          ),
        ),
        if (_hasHandles)
          for (final handle in handles)
            ..._handleWidgets(
              context: context,
              handle: handle,
              active: active == handle,
              at: handle == EditWorkoutHandle.start ? start : end,
              from: from,
              to: to,
              width: width,
            ),
      ],
    );
  }

  List<Widget> _handleWidgets({
    required BuildContext context,
    required EditWorkoutHandle handle,
    required bool active,
    required DateTime? at,
    required DateTime? from,
    required DateTime? to,
    required double width,
  }) {
    final colors = context.td;
    final centre = _centre(at, from, to, width);
    final gripWidth = active
        ? EditWorkoutTrimBar._activeHandleWidth
        : EditWorkoutTrimBar._handleWidth;
    final widgets = <Widget>[];
    if (active) {
      final maxLeft = width - EditWorkoutTrimBar._bubbleWidth;
      final left = maxLeft <= 0
          ? 0.0
          : (centre - EditWorkoutTrimBar._bubbleWidth / 2)
                .clamp(0.0, maxLeft)
                .toDouble();
      widgets.add(
        Positioned(
          left: left,
          top: 0,
          width: EditWorkoutTrimBar._bubbleWidth,
          height: EditWorkoutTrimBar._bubbleHeight,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
            decoration: BoxDecoration(
              color: colors.ink,
              borderRadius: BorderRadius.circular(TdSize.rMd),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                at == null ? EditWorkoutCopy.dash : EditWorkoutCopy.clock(at),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  fontFeatures: tdTabularFigures,
                  height: 14 / TdSize.fsCaption,
                  color: colors.bg,
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      final maxLeft = width - EditWorkoutTrimBar._labelWidth;
      final left = maxLeft <= 0
          ? 0.0
          : (centre - EditWorkoutTrimBar._labelWidth / 2)
                .clamp(0.0, maxLeft)
                .toDouble();
      final text = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: Text(
          at == null ? EditWorkoutCopy.dash : EditWorkoutCopy.clock(at),
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            fontFeatures: tdTabularFigures,
            height: 13 / TdSize.fsXs,
            color: colors.mut,
          ),
        ),
      );
      widgets.add(
        Positioned(
          left: left,
          top: EditWorkoutTrimBar._labelTop,
          width: EditWorkoutTrimBar._labelWidth,
          height: EditWorkoutTrimBar._handleTop - EditWorkoutTrimBar._labelTop,
          child: _picksTimes
              ? TdTap(
                  label: handle == EditWorkoutHandle.start
                      ? EditWorkoutCopy.startTime
                      : EditWorkoutCopy.endTime,
                  onTap: () => unawaited(_pickTime(handle)),
                  child: text,
                )
              // The handle under it says the same time.
              : ExcludeSemantics(child: text),
        ),
      );
    }
    widgets.add(
      Positioned(
        key: ValueKey(handle),
        left: centre - gripWidth / 2,
        top: EditWorkoutTrimBar._handleTop,
        width: gripWidth,
        height: EditWorkoutTrimBar._handleHeight,
        child: _spoken(
          handle,
          at,
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? colors.ac : colors.dg,
              borderRadius: BorderRadius.circular(TdSize.rSm),
              border: active ? Border.all(color: colors.dg, width: 1) : null,
            ),
            child: Icon(
              TdIcons.gripVertical,
              size: 10,
              color: active ? colors.onac : colors.bg,
            ),
          ),
        ),
      ),
    );
    return widgets;
  }

  /// The grip as a slider: its time, and a minute later or earlier while the
  /// handle can still move that way.
  Widget _spoken(EditWorkoutHandle handle, DateTime? at, Widget grip) {
    const step = EditWorkoutTrimBar._step;
    final later = controller.nudged(handle, step);
    final earlier = controller.nudged(handle, -step);
    return Semantics(
      container: true,
      slider: true,
      enabled: controller.editable,
      label: handle == EditWorkoutHandle.start
          ? EditWorkoutCopy.startHandle
          : EditWorkoutCopy.endHandle,
      value: at == null ? EditWorkoutCopy.dash : EditWorkoutCopy.clock(at),
      increasedValue: later == null ? null : EditWorkoutCopy.clock(later),
      decreasedValue: earlier == null ? null : EditWorkoutCopy.clock(earlier),
      onIncrease: later == null ? null : () => controller.nudge(handle, step),
      onDecrease: earlier == null
          ? null
          : () => controller.nudge(handle, -step),
      child: grip,
    );
  }
}

class _EditTrimPainter extends CustomPainter {
  const _EditTrimPainter({
    required this.bars,
    required this.start,
    required this.end,
    required this.from,
    required this.to,
    required this.showKept,
    required this.dl,
    required this.dim,
    required this.mut,
    required this.dg,
  });

  final List<EditWorkoutBar> bars;
  final DateTime? start;
  final DateTime? end;
  final DateTime? from;
  final DateTime? to;
  final bool showKept;
  final Color dl;
  final Color dim;
  final Color mut;
  final Color dg;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final slotWidth =
        math.max(0.0, size.width - 4) / EditWorkoutController.barSlots;
    final barWidth = math.min(6.0, math.max(2.0, slotWidth - 2));
    final offset =
        slotWidth > barWidth ? math.max(0.0, (slotWidth - 2 - barWidth) / 2) : 0.0;
    for (final bar in bars) {
      final height = bar.height.clamp(0.0, size.height);
      final left = 2 + bar.slot * slotWidth + offset;
      final rect = Rect.fromLTWH(left, size.height - height, barWidth, height);
      final paint = Paint()
        ..color = switch (bar.zone) {
          <= 1 => dl,
          2 => dim,
          3 => mut,
          _ => dg,
        };
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(TdSize.rBarLg)),
        paint,
      );
    }
    if (!showKept) return;
    final left = _centre(start, size.width);
    final right = _centre(end, size.width);
    if (right <= left) return;
    final rect = Rect.fromLTRB(
      left,
      EditWorkoutTrimBar._handleTop,
      right,
      EditWorkoutTrimBar._handleTop + EditWorkoutTrimBar._handleHeight,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = dg;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(TdSize.r8)),
      stroke,
    );
  }

  double _centre(DateTime? at, double width) {
    if (at == null || from == null || to == null || !to!.isAfter(from!)) {
      return 0;
    }
    final span = to!.difference(from!).inMilliseconds;
    if (span <= 0) return 0;
    final fraction = (at.difference(from!).inMilliseconds / span).clamp(
      0.0,
      1.0,
    );
    const inset = EditWorkoutTrimBar._sideInset;
    final travel = math.max(0.0, width - inset * 2);
    return inset + fraction * travel;
  }

  @override
  bool shouldRepaint(_EditTrimPainter old) =>
      old.bars != bars ||
      old.start != start ||
      old.end != end ||
      old.from != from ||
      old.to != to ||
      old.showKept != showKept ||
      old.dl != dl ||
      old.dim != dim ||
      old.mut != mut ||
      old.dg != dg;
}
