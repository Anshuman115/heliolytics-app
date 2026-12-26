// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Ready header: back, the sport pill and the strap status.
class ReadyHeader extends StatelessWidget {
  const ReadyHeader({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return WorkoutEndsRow(
      minHeight: 42,
      start: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp8,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            label: ReadyCopy.back,
            onPressed: Get.back<void>,
          ),
          Flexible(
            child: _SportPill(sport: controller.sport, onTap: _changeSport),
          ),
        ],
      ),
      end: _StrapStatus(controller: controller),
    );
  }

  Future<void> _changeSport() async {
    final picked = await Get.toNamed<Sport>(
      Routes.workoutSportChooser,
      parameters: {'mode': 'change', 'current': controller.sport.id},
    );
    if (picked != null) await controller.changeSport(picked);
  }
}

class _SportPill extends StatelessWidget {
  const _SportPill({required this.sport, required this.onTap});

  final Sport sport;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp5,
          TdSize.sp5,
          TdSize.sp12,
          TdSize.sp5,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(
                sportIconFor(title: sport.name, sportId: sport.id),
                size: 14,
                color: colors.onac,
              ),
            ),
            Flexible(
              child: Text(
                sport.name,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            Icon(TdIcons.chevronDown, size: 14, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

class _StrapStatus extends StatelessWidget {
  const _StrapStatus({required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final bpm = controller.bpm;
    final battery = controller.batteryPercent.value;
    final label = bpm == null
        ? (controller.connecting.value
              ? ReadyCopy.connecting
              : (controller.strapConnected
                    ? ReadyCopy.connected
                    : ReadyCopy.noStrap))
        : [
            '$bpm bpm',
            if (battery != null) '$battery%',
          ].join(ReadyCopy.separator);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp6,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: colors.ink, shape: BoxShape.circle),
        ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontFeatures: tdTabularFigures,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwMedium,
            color: colors.ink,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ],
    );
  }
}
