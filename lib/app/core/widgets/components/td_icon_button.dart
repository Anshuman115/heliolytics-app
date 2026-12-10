// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// Icon button variants: the raised card and the dark ink fill.
enum IconButtonKind { card, ink }

/// A 36 px square icon button.
class TdIconButton extends StatelessWidget {
  const TdIconButton({
    super.key,
    required this.icon,
    this.kind = IconButtonKind.card,
    this.onPressed,
  });

  final IconData icon;
  final IconButtonKind kind;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final card = kind == IconButtonKind.card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: card ? colors.card : colors.ink,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Icon(
          icon,
          size: card ? 18 : 17,
          color: card ? colors.ink : colors.ac,
        ),
      ),
    );
  }
}
