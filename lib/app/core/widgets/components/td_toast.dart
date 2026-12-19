// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The toast densities: the 42 px master, the 35 px strap row and the 40 px
/// in-screen notice the live workout draws above its controls.
enum TdToastSize { regular, compact, card }

/// A dark pill above the nav with an optional icon and a label. Visual only.
class TdToast extends StatelessWidget {
  const TdToast({
    super.key,
    this.icon,
    required this.label,
    this.size = TdToastSize.regular,
    this.iconColor,
    this.action,
  });

  final IconData? icon;
  final String label;
  final TdToastSize size;

  /// Overrides the icon's colour; null keeps the accent.
  final Color? iconColor;

  /// An action at the far end of the pill, e.g. the Undo of a delete; null
  /// keeps the label full width.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdToastSize.compact;
    final card = size == TdToastSize.card;
    final fontSize = compact
        ? TdSize.fsSm
        : (card ? TdSize.fsLabel : TdSize.fsBody);
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: compact
            ? TdSize.sp10
            : (card ? TdSize.sp11 : TdSize.sp12),
        horizontal: compact
            ? TdSize.sp15
            : (card ? TdSize.sp16 : TdSize.sp18),
      ),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(card ? TdSize.rXl : TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: compact ? 15 : (card ? 18 : 16),
              color: iconColor ?? colors.ac,
            ),
            const SizedBox(width: TdSize.sp8),
          ],
          if (action == null)
            Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: fontSize,
              fontWeight: TdWeight.fwBold,
              color: colors.bg,
              height: compact
                  ? 15 / fontSize
                  : (card ? 17 / fontSize : 18 / fontSize),
            ),
          )
          else ...[
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: fontSize,
                  fontWeight: TdWeight.fwBold,
                  color: colors.bg,
                  height: compact
                      ? 15 / fontSize
                      : (card ? 17 / fontSize : 18 / fontSize),
                ),
              ),
            ),
            action!,
          ],
        ],
      ),
    );
  }
}
