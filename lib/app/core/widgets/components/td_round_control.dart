// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The three fills of a round live control button.
enum RoundControlFill { card, accent, ink }

/// The 92 px labelled control of the live workout bottom row: a round button
/// with its caption under it.
class TdRoundControl extends StatelessWidget {
  const TdRoundControl({
    super.key,
    required this.fill,
    required this.icon,
    required this.iconSize,
    required this.size,
    required this.label,
    this.radius = TdSize.rPill,
    this.onTap,
  });

  /// The square's side; OpenPencil draws 60 and 76.
  final double size;

  final RoundControlFill fill;
  final double radius;
  final IconData icon;
  final double iconSize;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (background, foreground) = switch (fill) {
      RoundControlFill.card => (colors.card, colors.ink),
      RoundControlFill.accent => (colors.ac, colors.onac),
      RoundControlFill.ink => (colors.ink, colors.bg),
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: TdControlColumn(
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

/// A round live control that ends the workout after a one second hold.
class TdHoldControl extends StatefulWidget {
  const TdHoldControl({
    super.key,
    required this.label,
    required this.onComplete,
    this.onStart,
    this.onProgress,
    this.onCancel,
    this.duration = const Duration(seconds: 1),
    this.end = false,
  });

  final String label;

  /// Called when the hold reaches [duration].
  final VoidCallback onComplete;

  /// Called when the press starts, and when it ends before [duration].
  final VoidCallback? onStart;
  final VoidCallback? onCancel;

  /// Called with the 0 to 1 hold progress.
  final ValueChanged<double>? onProgress;

  final Duration duration;

  /// Draws the "hold to end" label instead of "hold to stop".
  final bool end;

  @override
  State<TdHoldControl> createState() => _TdHoldControlState();
}

class _TdHoldControlState extends State<TdHoldControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: widget.duration)
        ..addListener(_progress)
        ..addStatusListener(_finished);

  void _finished(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onComplete();
    }
  }

  void _progress() {
    if (_hold.isAnimating) {
      widget.onProgress?.call(_hold.value);
    }
  }

  void _down(TapDownDetails details) {
    widget.onStart?.call();
    _hold.forward(from: 0);
  }

  void _release() {
    if (!_hold.isAnimating) return;
    _hold.stop();
    _hold.value = 0;
    widget.onCancel?.call();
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
      child: TdControlColumn(
        label: widget.label,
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

/// The 92 px column a live control sits in: its button and its caption.
class TdControlColumn extends StatelessWidget {
  const TdControlColumn({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
              color: context.td.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}
