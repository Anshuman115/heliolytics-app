// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// The banner colours: the default card strip and the accent problem strip
/// the shared Trends pages draw.
enum TdBannerTone { card, accent }

/// The banner densities.
///
/// [problem] is the 68 px strip the Trends failed and offline frames draw:
/// 44 px icon, 12/14 padding, 16 px title and a compact action pill.
/// [problemCard] is the 66 px card the auth key failed save draws: 12 padding,
/// a 42 px tile, a 15 px title and a 12 px subtitle, with no action.
/// [notice] is the short edge strip the Today battery-low and offline banners
/// sit under.
/// [offline] is the 68 px "You're offline / Showing saved copy" strip the
/// settings pages and sheets draw: 12 padding, a 44 px tile, a 14 px title and
/// an 11 px caption.
enum TdBannerSize { regular, compact, problem, problemCard, notice, offline }

/// The problem strip at the top of a screen: an accent icon tile, a title over
/// a caption, and an action pill. The largest text sizes stack the three.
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
    this.actionAccent = false,
    this.actionColor,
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

  /// Fills the action pill with the accent colour instead of ink.
  final bool actionAccent;

  /// Overrides the action label's colour. Null keeps the tone's colour.
  final Color? actionColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdBannerSize.compact;
    final problem = size == TdBannerSize.problem;
    final problemCard = size == TdBannerSize.problemCard;
    final notice = size == TdBannerSize.notice;
    final offline = size == TdBannerSize.offline;
    final accent = tone == TdBannerTone.accent;
    final background = accent ? colors.ac : colors.card;
    final titleColor = accent ? colors.onac : colors.ink;
    final subtitleColor = accent ? colors.onac : colors.mut;
    final tileColor = accent ? colors.onac : colors.ac;
    final tileIconColor = accent ? colors.ac : colors.onac;
    final actionFill = actionAccent ? colors.ac : colors.ink;
    final actionTextColor =
        actionColor ??
        (actionAccent ? colors.onac : (accent ? colors.card : colors.bg));
    final tileSize = notice
        ? 36.0
        : (compact ? 34.0 : (problem || offline ? 44.0 : 42.0));
    final gap = problemCard
        ? TdSize.sp10
        : (notice ? TdSize.sp9 : (compact ? TdSize.sp10 : TdSize.sp12));
    final tile = Container(
      width: tileSize,
      height: tileSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(
          notice || compact
              ? TdSize.rLg
              : (problem || problemCard ? TdSize.rTile : TdSize.r15),
        ),
      ),
      child: Icon(
        icon,
        size: notice ? 19 : (compact ? 18 : (problem ? 24 : 22)),
        color: tileIconColor,
      ),
    );
    // Spoken as one item, title first. A label and no MergeSemantics: that one
    // would split the text from a tap around the whole banner.
    final text = Semantics(
      label: '$title\n$subtitle',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: compact || notice
                  ? TdSize.fsLabel
                  : (problem
                        ? TdSize.fsTitleSm
                        : (problemCard ? TdSize.fsBodyLg : TdSize.fsBody)),
              fontWeight: TdWeight.fwBold,
              color: titleColor,
              height: compact || notice
                  ? 17 / TdSize.fsLabel
                  : (problem
                        ? 20 / TdSize.fsTitleSm
                        : (problemCard
                              ? 19 / TdSize.fsBodyLg
                              : (offline ? 18 / TdSize.fsBody : null))),
            ),
          ),
          SizedBox(
            height: problem || problemCard || notice ? TdSize.sp2 : TdSize.sp1,
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: compact
                  ? TdSize.fsXs
                  : (problem || problemCard ? TdSize.fsSm : TdSize.fsCaption),
              fontWeight: TdWeight.fwRegular,
              color: subtitleColor,
              height: notice || offline
                  ? 14 / TdSize.fsCaption
                  : (compact
                        ? 13 / TdSize.fsXs
                        : (problem || problemCard ? 15 / TdSize.fsSm : null)),
            ),
          ),
        ],
      ),
    );
    final action = actionLabel == null
        ? null
        : TdTap(
            control: true,
            onTap: onAction,
            child: Container(
              padding: EdgeInsets.symmetric(
                vertical: compact
                    ? TdSize.sp7
                    : (problem || notice ? TdSize.sp6 : TdSize.sp8),
                horizontal: compact ? TdSize.sp11 : TdSize.sp12,
              ),
              decoration: BoxDecoration(
                color: actionFill,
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
          );
    return Container(
      padding: problemCard || offline
          ? const EdgeInsets.all(TdSize.sp12)
          : EdgeInsets.symmetric(
              vertical: notice
                  ? TdSize.sp8
                  : (problem ? TdSize.sp12 : TdSize.sp10),
              horizontal: notice
                  ? TdSize.sp9
                  : (compact
                        ? TdSize.sp12
                        : (problem ? TdSize.sp14 : TdSize.sp13)),
            ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          radius ??
              (notice
                  ? TdSize.rButton
                  : (compact || problem || problemCard || offline
                        ? TdSize.r22
                        : TdSize.r24)),
        ),
      ),
      child: tdStackedText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp8,
              children: [
                tile,
                SizedBox(width: double.infinity, child: text),
                ?action,
              ],
            )
          : Row(
              children: [
                tile,
                SizedBox(width: gap),
                Expanded(child: text),
                if (action != null) ...[
                  SizedBox(width: compact ? TdSize.sp10 : TdSize.sp12),
                  action,
                ],
              ],
            ),
    );
  }
}
