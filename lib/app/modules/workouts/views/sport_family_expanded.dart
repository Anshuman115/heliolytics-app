// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_grid.dart';

/// One family opened: its head, its sports and the family's note.
class SportFamilyExpanded extends StatelessWidget {
  const SportFamilyExpanded({
    super.key,
    required this.controller,
    required this.family,
  });

  final SportChooserController controller;
  final SportFamily family;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sports = controller.familySports(family);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => controller.toggleFamily(family),
            child: Row(
              spacing: TdSize.sp12,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rToggle),
                  ),
                  child: Icon(familyIcon(family), size: 18, color: colors.onac),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp1,
                    children: [
                      Text(
                        SportChooserCopy.familyTitle(family),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsTitle,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          height: 22 / TdSize.fsTitle,
                        ),
                      ),
                      Text(
                        SportChooserCopy.familySubtitle(family),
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
                Icon(TdIcons.chevronUp, size: 20, color: colors.mut),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              for (var start = 0; start < sports.length; start += 3)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (var index = start; index < start + 3; index++)
                      Expanded(
                        child: index < sports.length
                            ? _SportCell(
                                sport: sports[index],
                                controller: controller,
                              )
                            : const SizedBox(height: 62),
                      ),
                  ],
                ),
            ],
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              Icon(_noteIcon(family), size: 13, color: colors.acx),
              Text(
                _note(family),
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
        ],
      ),
    );
  }

  static IconData _noteIcon(SportFamily family) =>
      family == SportFamily.distance ? TdIcons.mapPin : TdIcons.heartPulse;

  static String _note(SportFamily family) => family == SportFamily.distance
      ? SportChooserCopy.routeNeedsGps
      : SportChooserCopy.timeStillCounts;
}

class _SportCell extends StatelessWidget {
  const _SportCell({required this.sport, required this.controller});

  final Sport sport;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.select(sport),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp9,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  sportIconFor(title: sport.name, sportId: sport.id),
                  size: 16,
                  color: colors.acx,
                ),
                if (sport.gps)
                  Icon(TdIcons.mapPin, size: 12, color: colors.mut),
              ],
            ),
            // OpenPencil sets these names in a 73.5 px box. Flutter's advance for
            // "Free training" is a hair wider, so tighten the tracking to keep
            // the one line OpenPencil draws.
            Text(
              sport.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 14 / TdSize.fsSm,
                letterSpacing: -0.04,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
