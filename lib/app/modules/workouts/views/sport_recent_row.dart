// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_grid.dart';

/// The last three sports, as chips.
class SportRecentRow extends StatelessWidget {
  const SportRecentRow({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final recent = controller.recent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: Text(
            SportChooserCopy.recent,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (final item in recent)
                _RecentChip(item: item, controller: controller),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecentChip extends StatelessWidget {
  const _RecentChip({required this.item, required this.controller});

  final RecentSport item;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.select(item.sport),
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp12,
          vertical: TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          spacing: TdSize.sp6,
          children: [
            Icon(sportIcon(item.sport), size: 14, color: colors.acx),
            Text(
              item.title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
            if (item.sport.gps)
              Icon(TdIcons.mapPin, size: 12, color: colors.mut),
          ],
        ),
      ),
    );
  }
}
