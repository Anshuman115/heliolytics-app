// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';

/// The Backup hero: the state's word, its chip and a one-line sub.
class BackupHero extends StatelessWidget {
  const BackupHero({
    super.key,
    required this.word,
    required this.chip,
    required this.sub,
    this.number = false,
    this.chipAccent = false,
    this.chipIcon,
  });

  final String word;
  final String chip;
  final String sub;

  /// Draws the word at the 84 px number size instead of 62.
  final bool number;

  /// Fills the chip with the accent colour.
  final bool chipAccent;

  final IconData? chipIcon;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final line = number ? TdSize.fsNum84 : TdSize.fsNum62;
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
                TdPill(
                  label: chip,
                  icon: chipIcon,
                  tone: chipAccent ? PillTone.accent : PillTone.well,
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
