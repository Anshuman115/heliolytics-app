// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';

/// The Updates hero: the state's word, its chip and a one-line sub.
class UpdatesHero extends StatelessWidget {
  const UpdatesHero({
    super.key,
    required this.word,
    required this.sub,
    this.chip,
    this.chipIcon,
    this.chipTone = PillTone.accent,
    this.line = TdSize.fsNum62,
  });

  final String word;
  final String sub;

  /// The chip beside the word; null draws no chip.
  final String? chip;
  final IconData? chipIcon;
  final PillTone chipTone;

  /// The word's line box: 62 for a version, 84 for a percent, 54 for
  /// "Installing".
  final double line;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final chipLabel = chip;
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: line,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Flexible(
                  child: Text(
                    word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: line,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: -1.5,
                      height: 1,
                    ),
                  ),
                ),
                if (chipLabel != null)
                  TdPill(
                    label: chipLabel,
                    icon: chipIcon,
                    tone: chipTone,
                    size: PillSize.compact,
                  ),
              ],
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}
