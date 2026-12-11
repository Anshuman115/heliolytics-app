// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The two toast densities: the 42 px master and the 35 px strap row.
enum TdToastSize { regular, compact }

/// A dark pill above the nav with an icon and a label. Visual only.
class TdToast extends StatelessWidget {
  const TdToast({
    super.key,
    required this.icon,
    required this.label,
    this.size = TdToastSize.regular,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final TdToastSize size;

  /// Overrides the icon's colour; null keeps the accent.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdToastSize.compact;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: compact ? TdSize.sp10 : TdSize.sp12,
        horizontal: compact ? TdSize.sp15 : TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Icon(icon, size: compact ? 15 : 16, color: iconColor ?? colors.ac),
          const SizedBox(width: TdSize.sp8),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: compact ? TdSize.fsSm : TdSize.fsBody,
              fontWeight: TdWeight.fwBold,
              color: colors.bg,
              height: compact ? 15 / TdSize.fsSm : 18 / TdSize.fsBody,
            ),
          ),
        ],
      ),
    );
  }
}
