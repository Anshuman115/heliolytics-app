// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';

/// A page's master switch: a bold title over a one-line subtitle, with a
/// [TdToggle] on the right. Not the icon-led row of a switch card.
///
/// A null [onChanged] locks the switch. Enlarged text wraps and the row grows
/// with it.
class TdSwitchRow extends StatelessWidget {
  const TdSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.dense = false,
    this.wrap = false,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// The row of at least 35 px with the smaller title, drawn under a hero; the
  /// default is at least 39 px.
  final bool dense;

  /// Lets the text of a [dense] row take more than one line.
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final oneLine = dense && !large && !wrap;
    final titleSize = dense ? TdSize.fsBodyLg : TdSize.fsTitleSm;
    final titleLine = dense ? 19.0 : 20.0;
    final subtitleSize = dense ? TdSize.fsCaption : TdSize.fsSm;
    final subtitleLine = dense ? 14.0 : 15.0;
    final row = Row(
      spacing: large || wrap ? TdSize.sp12 : 0,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: dense ? TdSize.sp2 : 0,
            children: [
              Text(
                title,
                maxLines: oneLine ? 1 : null,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: titleSize,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: titleLine / titleSize,
                ),
              ),
              Text(
                subtitle,
                maxLines: oneLine ? 1 : null,
                overflow: oneLine ? TextOverflow.ellipsis : null,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: subtitleSize,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: subtitleLine / subtitleSize,
                ),
              ),
            ],
          ),
        ),
        TdToggle(label: title, value: value, onChanged: onChanged),
      ],
    );
    return dense
        ? Padding(
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp4,
              TdSize.sp2,
              TdSize.sp4,
              0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 35),
              child: row,
            ),
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 39),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp2,
                horizontal: TdSize.sp4,
              ),
              child: row,
            ),
          );
  }
}
