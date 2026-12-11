// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_grid.dart';

/// The five families that stay collapsed under the open one.
class SportOtherFamilies extends StatelessWidget {
  const SportOtherFamilies({
    super.key,
    required this.controller,
    required this.open,
  });

  final SportChooserController controller;
  final SportFamily open;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final others = [
      for (final family in SportFamily.values)
        if (family != open) family,
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp4,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          for (var index = 0; index < others.length; index++)
            _FamilyRow(
              family: others[index],
              controller: controller,
              first: index == 0,
            ),
        ],
      ),
    );
  }
}

class _FamilyRow extends StatelessWidget {
  const _FamilyRow({
    required this.family,
    required this.controller,
    required this.first,
  });

  final SportFamily family;
  final SportChooserController controller;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.toggleFamily(family),
      child: SizedBox(
        height: 36,
        child: Stack(
          children: [
            if (!first)
              Positioned(
                top: 0,
                left: 30,
                right: 0,
                child: Container(height: 1, color: colors.line),
              ),
            Positioned.fill(
              child: Row(
                spacing: TdSize.sp12,
                children: [
                  Icon(familyIcon(family), size: 18, color: colors.acx),
                  Text(
                    SportChooserCopy.familyTitle(family),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwSemibold,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${controller.familyCount(family)}',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                  Icon(TdIcons.chevronDown, size: 16, color: colors.mut),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
