// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_grid.dart';

/// The row the button acts on: the selected match, else the first one.
Sport? sportSearchChoice(SportChooserController controller) {
  final rows = controller.results;
  if (rows.isEmpty) return null;
  final selected = controller.selected.value;
  if (selected != null && rows.any((sport) => sport.id == selected.id)) {
    return selected;
  }
  return rows.first;
}

/// The search typing frame: the matches and the hand-written note.
class SportSearchResults extends StatelessWidget {
  const SportSearchResults({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final rows = controller.results;
      final choice = sportSearchChoice(controller);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
            child: Row(
              children: [
                Text(SportChooserCopy.results, style: _captionStyle(colors)),
                const Spacer(),
                Text(
                  SportChooserCopy.sportsCount(rows.length),
                  style: _captionStyle(colors),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: TdSize.sp16,
              vertical: TdSize.sp6,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              children: [
                for (var index = 0; index < rows.length; index++)
                  _ResultRow(
                    sport: rows[index],
                    first: index == 0,
                    chosen: rows[index].id == choice?.id,
                    controller: controller,
                  ),
              ],
            ),
          ),
          Text(
            SportChooserCopy.topMatchFirst,
            style: TextStyle(
              fontFamily: TdFont.fontHand,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwSemibold,
              color: colors.acx,
              height: 30 / TdSize.fsHand,
            ),
          ),
        ],
      );
    });
  }

  static TextStyle _captionStyle(TdColors colors) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    color: colors.mut,
    height: 14 / TdSize.fsCaption,
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.sport,
    required this.first,
    required this.chosen,
    required this.controller,
  });

  final Sport sport;
  final bool first;
  final bool chosen;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.select(sport),
      child: SizedBox(
        height: 58,
        child: Stack(
          children: [
            if (!first)
              Positioned(
                top: 0,
                left: 50,
                right: 0,
                child: Container(height: 1, color: colors.line),
              ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: TdSize.sp10),
                child: Row(
                  spacing: TdSize.sp12,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: chosen ? colors.ac : colors.well,
                        borderRadius: BorderRadius.circular(TdSize.rLg),
                      ),
                      child: Icon(
                        sportIcon(sport),
                        size: 17,
                        color: chosen ? colors.onac : colors.acx,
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
                              fontSize: TdSize.fsBodyLg,
                              fontWeight: TdWeight.fwBold,
                              color: colors.ink,
                              height: 19 / TdSize.fsBodyLg,
                            ),
                          ),
                          Text(
                            SportChooserCopy.familyTitle(sport.family),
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
                    if (sport.gps)
                      Icon(TdIcons.mapPin, size: 15, color: colors.mut),
                    Icon(TdIcons.chevronRight, size: 18, color: colors.mut),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The no results frame: the search miss card.
class SportNoResults extends StatelessWidget {
  const SportNoResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.all(TdSize.sp20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.searchX, size: 22, color: colors.acx),
          ),
          Text(
            SportChooserCopy.noSportCalled(query),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 28 / TdSize.fsH3,
            ),
          ),
          Text(
            SportChooserCopy.timeStillCounts,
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
