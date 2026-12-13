// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// Button variants: the accent primary and the quiet secondary.
enum ButtonKind { primary, secondary }

/// A full-width button with an optional leading icon: 48 px, the size most
/// Pen screens draw; the setup wizard draws it 52 px ([TdButton.setup]) and a
/// screen can pass [height] for its own frame.
class TdButton extends StatelessWidget {
  const TdButton({
    super.key,
    required this.label,
    this.icon,
    this.kind = ButtonKind.primary,
    this.disabled = false,
    this.onPressed,
    this.height = 48,
    this.radius = TdSize.rButton,
  });

  /// The 52 px button of the setup wizard screens.
  const TdButton.setup({
    super.key,
    required this.label,
    this.icon,
    this.kind = ButtonKind.primary,
    this.disabled = false,
    this.onPressed,
    this.height = 52,
    this.radius = TdSize.rButton,
  });

  final double height;

  final String label;
  final IconData? icon;
  final ButtonKind kind;

  /// The Pen quiet button on the failed day draws 44 px with the tile radius.
  final double radius;

  /// Draws the Pen disabled treatment: a `well` fill with `dim` content.
  final bool disabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final primary = kind == ButtonKind.primary && !disabled;
    final content = disabled
        ? colors.dim
        : (primary ? colors.onac : colors.ink);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : onPressed,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: primary ? colors.ac : colors.well,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              if (icon == TdIcons.loader)
                _Spinning(child: Icon(icon, size: 18, color: content))
              else
                Icon(icon, size: 18, color: content),
              const SizedBox(width: TdSize.sp8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: TdWeight.fwBold,
                  color: content,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Turns [child] continuously while the framework animations are enabled.
class _Spinning extends StatefulWidget {
  const _Spinning({required this.child});

  final Widget child;

  @override
  State<_Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<_Spinning>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Spinning oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) unawaited(_controller.repeat());
    } else if (_controller.isAnimating || _controller.value != 0) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(turns: _controller, child: widget.child);
  }
}
