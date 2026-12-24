// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';

/// A page's master switch: a bold title over a one-line subtitle, with a
/// [TdToggle] on the right. Not the icon-led row of a switch card.
///
/// A null [onChanged] leaves the switch untappable.
class TdSwitchRow extends StatelessWidget {
  const TdSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.dense = false,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// The 35 px row with the smaller title, drawn under a hero; the default
  /// is the 39 px row.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final titleSize = dense ? TdSize.fsBodyLg : TdSize.fsTitleSm;
    final titleLine = dense ? 19.0 : 20.0;
    final subtitleSize = dense ? TdSize.fsCaption : TdSize.fsSm;
    final subtitleLine = dense ? 14.0 : 15.0;
    final row = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: dense ? TdSize.sp2 : 0,
            children: [
              Text(
                title,
                maxLines: dense ? 1 : null,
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
                maxLines: dense ? 1 : null,
                overflow: dense ? TextOverflow.ellipsis : null,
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
            child: SizedBox(height: 35, child: row),
          )
        : SizedBox(
            height: 39,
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
