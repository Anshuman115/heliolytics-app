// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The banner colours: the default card strip and the accent problem strip
/// the shared Trends pages draw.
enum TdBannerTone { card, accent }

/// The banner densities.
///
/// [problem] is the 68 px strip the Trends failed and offline frames draw:
/// 44 px icon, 12/14 padding, 16 px title and a compact action pill.
enum TdBannerSize { regular, compact, problem }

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
    this.tone = TdBannerTone.card,
    this.radius,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final TdBannerSize size;
  final TdBannerTone tone;

  /// Overrides the strip's corner radius. Null keeps the size's radius.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdBannerSize.compact;
    final problem = size == TdBannerSize.problem;
    final accent = tone == TdBannerTone.accent;
    final background = accent ? colors.ac : colors.card;
    final titleColor = accent ? colors.onac : colors.ink;
    final subtitleColor = accent ? colors.onac : colors.mut;
    final tileColor = accent ? colors.onac : colors.ac;
    final tileIconColor = accent ? colors.ac : colors.onac;
    final actionTextColor = accent ? colors.card : colors.bg;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: problem ? TdSize.sp12 : TdSize.sp10,
        horizontal: compact
            ? TdSize.sp12
            : (problem ? TdSize.sp14 : TdSize.sp13),
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          radius ?? (compact || problem ? TdSize.r22 : TdSize.r24),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 34 : (problem ? 44 : 42),
            height: compact ? 34 : (problem ? 44 : 42),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tileColor,
              borderRadius: BorderRadius.circular(
                compact ? TdSize.rLg : (problem ? TdSize.rTile : TdSize.r15),
              ),
            ),
            child: Icon(
              icon,
              size: compact ? 18 : (problem ? 24 : 22),
              color: tileIconColor,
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
                    fontSize: compact
                        ? TdSize.fsLabel
                        : (problem ? TdSize.fsTitleSm : TdSize.fsBody),
                    fontWeight: TdWeight.fwBold,
                    color: titleColor,
                    height: compact
                        ? 17 / TdSize.fsLabel
                        : (problem ? 20 / TdSize.fsTitleSm : null),
                  ),
                ),
                SizedBox(height: problem ? TdSize.sp2 : TdSize.sp1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact
                        ? TdSize.fsXs
                        : (problem ? TdSize.fsSm : TdSize.fsCaption),
                    fontWeight: TdWeight.fwRegular,
                    color: subtitleColor,
                    height: compact
                        ? 13 / TdSize.fsXs
                        : (problem ? 15 / TdSize.fsSm : null),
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
                  vertical: compact
                      ? TdSize.sp7
                      : (problem ? TdSize.sp6 : TdSize.sp8),
                  horizontal: compact ? TdSize.sp11 : TdSize.sp12,
                ),
                decoration: BoxDecoration(
                  color: colors.ink,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact ? TdSize.fsXs : TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    color: actionTextColor,
                    height: compact
                        ? 13 / TdSize.fsXs
                        : (problem ? 15 / TdSize.fsSm : null),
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
