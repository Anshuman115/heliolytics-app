// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// Icon button variants: the raised card, the dark ink fill and the quiet
/// well pill the auth key eye toggle draws.
enum IconButtonKind { card, ink, well }

/// An icon button, 36 px unless [size] says otherwise.
class TdIconButton extends StatelessWidget {
  const TdIconButton({
    super.key,
    required this.icon,
    this.kind = IconButtonKind.card,
    this.onPressed,
    this.label,
    this.size = 36,
    this.iconSize,
  });

  final IconData icon;
  final IconButtonKind kind;
  final VoidCallback? onPressed;

  /// What a screen reader calls the button.
  final String? label;

  /// The square's side; OpenPencil draws 36 except the 34 px eye toggle.
  final double size;

  /// Overrides the icon's side; null keeps the kind's default.
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final card = kind == IconButtonKind.card;
    final well = kind == IconButtonKind.well;
    return TdTap(
      label: label,
      // With no name and no tap it is a picture, not a button.
      control: label != null,
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: card ? colors.card : (well ? colors.well : colors.ink),
          borderRadius: BorderRadius.circular(
            well ? TdSize.rPill : TdSize.rButton,
          ),
        ),
        child: Icon(
          icon,
          size: iconSize ?? (card ? 18 : (well ? 16 : 17)),
          color: card ? colors.ink : (well ? colors.ink : colors.acOnInk),
        ),
      ),
    );
  }
}
