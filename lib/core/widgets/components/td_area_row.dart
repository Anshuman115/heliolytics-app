// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// A settings row of at least 64 px: the 40 px icon tile, the title over its
/// summary, and the chevron. Enlarged text wraps and the row grows with it; at
/// the largest sizes the text takes the full width under the tile.
///
/// The loading state swaps the summary for a 10 px skeleton of the row's own
/// width; the warning state tints the tile and the summary with the accent.
class TdAreaRow extends StatelessWidget {
  const TdAreaRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.valueColor,
    this.loading = false,
    this.skeletonWidth = 100,
    this.warning = false,
    this.first = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;

  /// Overrides the summary's colour; null keeps the muted body colour.
  final Color? valueColor;

  final bool loading;

  /// The loading skeleton's width, read off the OpenPencil row.
  final double skeletonWidth;

  /// Draws the tile in the accent colour with the summary in `acx`.
  final bool warning;

  final bool first;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final tile = Container(
      width: 40,
      // The divider takes its 1 px from the tile, not from the row.
      height: first ? 40 : 39,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: warning ? colors.ac : colors.well,
        borderRadius: BorderRadius.circular(TdSize.rToggle),
      ),
      child: Icon(icon, size: 20, color: warning ? colors.onac : colors.acx),
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp3,
      children: [
        Text(
          label,
          maxLines: large ? null : 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTitleSm,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 20 / TdSize.fsTitleSm,
          ),
        ),
        if (loading)
          Container(
            width: skeletonWidth,
            height: 10,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
          )
        else if (value != null && value!.isNotEmpty)
          Text(
            value!,
            maxLines: large ? null : 1,
            overflow: large ? null : TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: valueColor ?? colors.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
      ],
    );
    final chevron = Icon(TdIcons.chevronRight, size: 16, color: colors.dim);
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        decoration: first
            ? null
            : BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
        child: tdStackedText(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp6,
                children: [
                  Row(children: [tile, const Spacer(), chevron]),
                  text,
                ],
              )
            : Row(
                spacing: TdSize.sp12,
                children: [
                  tile,
                  Expanded(child: text),
                  chevron,
                ],
              ),
      ),
    );
  }
}
