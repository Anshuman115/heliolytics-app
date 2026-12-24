// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';

/// The live hero card: the state caption, the number, and the caption under
/// it with the hand note beside it.
class LiveModesHero extends StatelessWidget {
  const LiveModesHero({
    super.key,
    required this.caption,
    required this.value,
    this.chip,
    this.foot,
    this.note,
  });

  final String caption;
  final String value;
  final Widget? chip;
  final String? foot;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          SizedBox(
            height: 29,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    caption,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.mut,
                      letterSpacing: TdSize.lsCaps,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ),
                if (chip != null) chip!,
              ],
            ),
          ),
          SizedBox(
            height: 86,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsHero,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -5,
                    height: 0.9,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 28,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (foot != null)
                  Flexible(
                    child: Text(
                      foot!,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        letterSpacing: 1,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                if (note != null)
                  TdHandNote(note!, size: TdHandNoteSize.compact),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
