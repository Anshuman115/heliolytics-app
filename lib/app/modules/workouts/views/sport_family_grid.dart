// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The glyph OpenPencil draws for [family].
IconData familyIcon(SportFamily family) => switch (family) {
  SportFamily.distance => TdIcons.footprints,
  SportFamily.indoorCardio => TdIcons.heartPulse,
  SportFamily.strengthIntervals => TdIcons.dumbbell,
  SportFamily.mindBody => TdIcons.flower2,
  SportFamily.games => TdIcons.trophy,
  SportFamily.other => TdIcons.shapes,
};

/// The glyph OpenPencil draws for [sport], falling back to its family's.
IconData sportIcon(Sport sport) => switch (sport.id) {
  'run' || 'walk' || 'treadmill' || 'indoor_walk' => TdIcons.footprints,
  'trail_run' => TdIcons.trees,
  'hike' => TdIcons.mountain,
  'mountain_hike' || 'skiing' || 'rock_climbing' => TdIcons.mountainSnow,
  'outdoor_cycling' || 'indoor_cycling' || 'spin_bike' => TdIcons.bike,
  'open_water_swim' || 'pool_swim' || 'battle_rope' => TdIcons.waves,
  'rucking' => TdIcons.backpack,
  'dog_walking' => TdIcons.dog,
  'elliptical' || 'stretching' => TdIcons.activity,
  'rowing_machine' || 'cross_training' => TdIcons.repeat,
  'hiit' => TdIcons.flame,
  'stairs' || 'stepper' => TdIcons.trendingUp,
  'jump_rope' || 'martial_arts' => TdIcons.zap,
  'aerobics' => TdIcons.heartPulse,
  'dance' => TdIcons.music,
  'strength' || 'free_training' => TdIcons.dumbbell,
  'core' || 'cricket' => TdIcons.target,
  'climbing' => TdIcons.mountain,
  'yoga' => TdIcons.flower2,
  'pilates' => TdIcons.personStanding,
  'tai_chi' => TdIcons.leaf,
  'football' ||
  'basketball' ||
  'tennis' ||
  'table_tennis' ||
  'volleyball' ||
  'squash' => TdIcons.circle,
  'badminton' || 'skating' => TdIcons.wind,
  'golf' => TdIcons.flag,
  _ => familyIcon(sport.family),
};

/// The six family cards, two per row.
class SportFamilyGrid extends StatelessWidget {
  const SportFamilyGrid({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final families = SportFamily.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < families.length; index += 2)
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(child: _FamilyCard(controller, families[index])),
              if (index + 1 < families.length)
                Expanded(child: _FamilyCard(controller, families[index + 1])),
            ],
          ),
      ],
    );
  }
}

class _FamilyCard extends StatelessWidget {
  const _FamilyCard(this.controller, this.family);

  final SportChooserController controller;
  final SportFamily family;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.toggleFamily(family),
      child: Container(
        height: 74,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp14,
          vertical: TdSize.sp11,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rChip),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(familyIcon(family), size: 18, color: colors.acx),
                const Spacer(),
                Text(
                  '${controller.familyCount(family)}',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ],
            ),
            Text(
              SportChooserCopy.familyTitle(family),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 16 / TdSize.fsBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
