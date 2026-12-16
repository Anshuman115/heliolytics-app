// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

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
    this.size = 36,
    this.iconSize,
  });

  final IconData icon;
  final IconButtonKind kind;
  final VoidCallback? onPressed;

  /// The square's side; OpenPencil draws 36 except the 34 px eye toggle.
  final double size;

  /// Overrides the icon's side; null keeps the kind's default.
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final card = kind == IconButtonKind.card;
    final well = kind == IconButtonKind.well;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: card ? colors.card : (well ? colors.well : colors.ink),
          borderRadius: BorderRadius.circular(well ? TdSize.rPill : TdSize.rButton),
        ),
        child: Icon(
          icon,
          size: iconSize ?? (card ? 18 : (well ? 16 : 17)),
          color: card ? colors.ink : (well ? colors.ink : colors.ac),
        ),
      ),
    );
  }
}
