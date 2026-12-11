// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The banner densities.
///
/// [large] is the taller problem strip (44 px icon, 12/14 padding) that Pen
/// draws for a failed or offline Trends range. [notice] is the short edge
/// strip the Today battery-low and offline banners sit under.
enum TdBannerSize { regular, compact, large, notice }

/// The problem strip at the top of a screen: an accent icon tile, a title over
/// a caption, and an action pill.
class TdBanner extends StatelessWidget {
  const TdBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.size = TdBannerSize.regular,
    this.actionAccent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final TdBannerSize size;

  /// Fills the action pill with the accent colour instead of ink.
  final bool actionAccent;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdBannerSize.compact;
    final large = size == TdBannerSize.large;
    final notice = size == TdBannerSize.notice;
    final titleSize = compact || notice ? TdSize.fsLabel : TdSize.fsBody;
    final subtitleSize = compact
        ? TdSize.fsXs
        : (large ? TdSize.fsSm : TdSize.fsCaption);
    final tile = notice ? 36.0 : (compact ? 34.0 : (large ? 44.0 : 42.0));
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: notice ? TdSize.sp8 : (large ? TdSize.sp12 : TdSize.sp10),
        horizontal: notice
            ? TdSize.sp9
            : (compact ? TdSize.sp12 : (large ? TdSize.sp14 : TdSize.sp13)),
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(
          notice
              ? TdSize.rButton
              : (compact || large ? TdSize.r22 : TdSize.r24),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: tile,
            height: tile,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(
                notice || compact
                    ? TdSize.rLg
                    : (large ? TdSize.rTile : TdSize.r15),
              ),
            ),
            child: Icon(
              icon,
              size: notice ? 19 : (compact ? 18 : (large ? 24 : 22)),
              color: colors.onac,
            ),
          ),
          SizedBox(
            width: notice ? TdSize.sp9 : (compact ? TdSize.sp10 : TdSize.sp12),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: titleSize,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: compact || notice ? 17 / TdSize.fsLabel : null,
                  ),
                ),
                SizedBox(height: notice || large ? TdSize.sp2 : TdSize.sp1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: subtitleSize,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: notice
                        ? 14 / TdSize.fsCaption
                        : (compact
                              ? 13 / TdSize.fsXs
                              : (large ? 15 / TdSize.fsSm : null)),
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
                  vertical: notice
                      ? TdSize.sp6
                      : (compact
                            ? TdSize.sp7
                            : (large ? TdSize.sp10 : TdSize.sp8)),
                  horizontal: notice
                      ? TdSize.sp12
                      : (compact
                            ? TdSize.sp11
                            : (large ? TdSize.sp16 : TdSize.sp12)),
                ),
                decoration: BoxDecoration(
                  color: actionAccent ? colors.ac : colors.ink,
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
                    color: actionAccent ? colors.onac : colors.bg,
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
