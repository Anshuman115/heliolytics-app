// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The bottom row: lap, pause or resume, and the hold-to-end button.
class LiveDistanceControls extends StatelessWidget {
  const LiveDistanceControls({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final paused =
        state == LiveDistanceState.paused ||
        state == LiveDistanceState.autoPaused;
    return SizedBox(
      height: 96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (paused)
              const SizedBox(width: 92, height: 60)
            else
              _RoundControl(
                size: 60,
                fill: ButtonFill.card,
                radius: TdSize.rPill,
                icon: TdIcons.flag,
                iconSize: 22,
                label: LiveDistanceCopy.lapLabel,
                onTap: controller.lap,
              ),
            _RoundControl(
              size: 76,
              fill: ButtonFill.accent,
              radius: TdSize.rPill,
              icon: paused ? TdIcons.play : TdIcons.pause,
              iconSize: 30,
              label: paused ? LiveDistanceCopy.resume : LiveDistanceCopy.pause,
              onTap: paused ? controller.resume : controller.pause,
            ),
            _HoldControl(controller: controller, end: paused),
          ],
        ),
      ),
    );
  }
}

enum ButtonFill { card, accent, ink }

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.size,
    required this.fill,
    required this.radius,
    required this.icon,
    required this.iconSize,
    required this.label,
    required this.onTap,
  });

  final double size;
  final ButtonFill fill;
  final double radius;
  final IconData icon;
  final double iconSize;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (background, foreground) = switch (fill) {
      ButtonFill.card => (colors.card, colors.ink),
      ButtonFill.accent => (colors.ac, colors.onac),
      ButtonFill.ink => (colors.ink, colors.bg),
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _ControlColumn(
        size: size,
        label: label,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Icon(icon, size: iconSize, color: foreground),
        ),
      ),
    );
  }
}

class _ControlColumn extends StatelessWidget {
  const _ControlColumn({
    required this.size,
    required this.label,
    required this.child,
  });

  final double size;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: 92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp6,
        children: [
          child,
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}

/// The square button that ends the workout after a one second hold.
class _HoldControl extends StatefulWidget {
  const _HoldControl({required this.controller, required this.end});

  final LiveDistanceController controller;
  final bool end;

  @override
  State<_HoldControl> createState() => _HoldControlState();
}

class _HoldControlState extends State<_HoldControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(
          vsync: this,
          duration: LiveDistanceController.holdDuration,
        )
        ..addListener(_progress)
        ..addStatusListener(_finished);

  void _finished(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      unawaited(widget.controller.completeHold());
    }
  }

  void _progress() {
    if (_hold.isAnimating) {
      widget.controller.holdProgress.value = _hold.value;
    }
  }

  void _down(TapDownDetails details) {
    unawaited(widget.controller.beginHold());
    _hold.forward(from: 0);
  }

  void _release() {
    if (!_hold.isAnimating) return;
    _hold.stop();
    _hold.value = 0;
    widget.controller.cancelHold();
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _down,
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      child: _ControlColumn(
        size: 60,
        label: widget.end
            ? LiveDistanceCopy.holdToEnd
            : LiveDistanceCopy.holdToStop,
        child: Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.td.ink,
            borderRadius: BorderRadius.circular(TdSize.rChip),
          ),
          child: Icon(TdIcons.square, size: 22, color: context.td.bg),
        ),
      ),
    );
  }
}
