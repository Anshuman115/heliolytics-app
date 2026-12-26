// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_spinning.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// Button variants: the accent primary and the quiet secondary.
enum ButtonKind { primary, secondary }

/// A full-width button with an optional leading icon: 48 px, the size most
/// OpenPencil screens draw; the setup wizard draws it 52 px ([TdButton.setup]) and a
/// screen can pass [height] for its own frame. Enlarged text takes a second
/// line, and the button grows with it.
class TdButton extends StatelessWidget {
  const TdButton({
    super.key,
    required this.label,
    this.icon,
    this.kind = ButtonKind.primary,
    this.disabled = false,
    this.dimmed = false,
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
    this.dimmed = false,
    this.onPressed,
    this.height = 52,
    this.radius = TdSize.rButton,
  });

  /// The least the button takes.
  final double height;

  final String label;
  final IconData? icon;
  final ButtonKind kind;

  /// The OpenPencil quiet button on the failed day draws 44 px with the tile radius.
  final double radius;

  /// Draws the OpenPencil disabled treatment: a `well` fill with `dim` content.
  /// A button with no [onPressed] is drawn so too, unless it shows a loader:
  /// a control that cannot act never looks as if it could.
  final bool disabled;

  /// Draws the OpenPencil offline treatment: the button as it looks enabled, at 40 %
  /// opacity, and no tap.
  final bool dimmed;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final disabled =
        this.disabled ||
        (onPressed == null && !dimmed && icon != TdIcons.loader);
    final primary = kind == ButtonKind.primary && !disabled;
    final content = disabled
        ? colors.dim
        : (primary ? colors.onac : colors.ink);
    final button = TdTap(
      control: true,
      onTap: disabled || dimmed ? null : onPressed,
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: height),
        padding: large
            ? const EdgeInsets.symmetric(
                vertical: TdSize.sp6,
                horizontal: TdSize.sp8,
              )
            : null,
        decoration: BoxDecoration(
          color: primary ? colors.ac : colors.well,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              if (icon == TdIcons.loader)
                TdSpinning(child: Icon(icon, size: 18, color: content))
              else
                Icon(icon, size: 18, color: content),
              const SizedBox(width: TdSize.sp8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: large ? 2 : 1,
                textAlign: large ? TextAlign.center : null,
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
    return dimmed ? Opacity(opacity: 0.4, child: button) : button;
  }
}
