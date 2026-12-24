// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

/// The Ready hero: the workout counts up and ends when the user stops it.
class ReadyHeroCard extends StatelessWidget {
  const ReadyHeroCard({super.key, required this.sport});

  final Sport sport;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            height: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  ReadyCopy.time,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                Text(
                  ReadyCopy.countsUp,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 64,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                ReadyCopy.justDo(sport),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsDisplaySm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  letterSpacing: -2.88,
                  height: 1,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 17,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.timer, size: 14, color: colors.acx),
                Text(
                  ReadyCopy.endsWhenStop,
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
          ),
        ],
      ),
    );
  }
}
