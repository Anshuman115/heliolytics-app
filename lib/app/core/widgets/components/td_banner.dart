// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The problem strip at the top of a screen: an accent icon tile, a title over
/// a caption, and an ink action pill.
class TdBanner extends StatelessWidget {
  const TdBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp13,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.r24),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.r15),
            ),
            child: Icon(icon, size: 22, color: colors.onac),
          ),
          const SizedBox(width: TdSize.sp12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: TdSize.sp1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: TdSize.sp12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp8,
                horizontal: TdSize.sp12,
              ),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                actionLabel,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.bg,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
