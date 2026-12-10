// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// Button variants: the accent primary and the quiet secondary.
enum ButtonKind { primary, secondary }

/// A full-width 48 px button with an optional leading icon.
class TdButton extends StatelessWidget {
  const TdButton({
    super.key,
    required this.label,
    this.icon,
    this.kind = ButtonKind.primary,
    this.disabled = false,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final ButtonKind kind;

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
        height: 48,
        decoration: BoxDecoration(
          color: primary ? colors.ac : colors.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: content),
              const SizedBox(width: TdSize.sp8),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
