// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The banner densities.
///
/// [large] is the taller problem strip (44 px icon, 12/14 padding) that the
/// Pen draws for a failed or offline Trends range.
enum TdBannerSize { regular, compact, large }

/// The problem strip at the top of a screen: an accent icon tile, a title over
/// a caption, and an ink action pill.
class TdBanner extends StatelessWidget {
  const TdBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.size = TdBannerSize.regular,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final TdBannerSize size;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdBannerSize.compact;
    final large = size == TdBannerSize.large;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: large ? TdSize.sp12 : TdSize.sp10,
        horizontal: compact ? TdSize.sp12 : (large ? TdSize.sp14 : TdSize.sp13),
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(
          compact || large ? TdSize.r22 : TdSize.r24,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 34 : (large ? 44 : 42),
            height: compact ? 34 : (large ? 44 : 42),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(
                compact ? TdSize.rLg : (large ? TdSize.rTile : TdSize.r15),
              ),
            ),
            child: Icon(
              icon,
              size: compact ? 18 : (large ? 24 : 22),
              color: colors.onac,
            ),
          ),
          SizedBox(width: compact ? TdSize.sp10 : TdSize.sp12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact ? TdSize.fsLabel : TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: compact ? 17 / TdSize.fsLabel : null,
                  ),
                ),
                SizedBox(height: large ? TdSize.sp2 : TdSize.sp1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact
                        ? TdSize.fsXs
                        : (large ? TdSize.fsSm : TdSize.fsCaption),
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: compact
                        ? 13 / TdSize.fsXs
                        : (large ? 15 / TdSize.fsSm : null),
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null) ...[
            SizedBox(width: compact ? TdSize.sp10 : TdSize.sp12),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Container(
                padding: EdgeInsets.symmetric(
                  vertical: compact ? TdSize.sp7 : (large ? TdSize.sp10 : TdSize.sp8),
                  horizontal: compact ? TdSize.sp11 : (large ? TdSize.sp16 : TdSize.sp12),
                ),
                decoration: BoxDecoration(
                  color: colors.ink,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact
                        ? TdSize.fsXs
                        : (large ? TdSize.fsLabel : TdSize.fsSm),
                    fontWeight: TdWeight.fwBold,
                    color: colors.bg,
                    height: compact ? 13 / TdSize.fsXs : null,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
