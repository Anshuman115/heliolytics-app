// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The sport the change screen replaces, with the goal the flow passed in.
class SportNowCard extends StatelessWidget {
  const SportNowCard({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sport = controller.currentSport;
    if (sport == null) return const SizedBox.shrink();
    final detail = controller.currentDetail;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
            child: Text(
              SportChooserCopy.now,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
                child: Icon(
                  sportIconFor(title: sport.name, sportId: sport.id),
                  size: 20,
                  color: colors.onac,
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp1,
                  children: [
                    Text(
                      sport.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValue,
                        fontWeight: TdWeight.fwBold,
                        color: colors.ink,
                        height: 24 / TdSize.fsValue,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.mut,
                          height: 15 / TdSize.fsSm,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              Icon(TdIcons.arrowRightLeft, size: 14, color: colors.acx),
              Text(
                SportChooserCopy.goalCarries,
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
        ],
      ),
    );
  }
}
