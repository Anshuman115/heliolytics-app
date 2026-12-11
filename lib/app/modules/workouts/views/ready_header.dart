// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Ready header: back, the sport pill and the strap status.
class ReadyHeader extends StatelessWidget {
  const ReadyHeader({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          _BackButton(onTap: Get.back<void>),
          _SportPill(sport: controller.sport, onTap: _changeSport),
          const Spacer(),
          _StrapStatus(controller: controller),
        ],
      ),
    );
  }

  Future<void> _changeSport() async {
    final picked = await Get.toNamed<Sport>(
      Routes.workoutSportChooser,
      parameters: {'mode': 'change', 'current': controller.sport.id},
    );
    if (picked == null || picked.id == controller.sport.id) return;
    Get.offNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: picked.id},
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Icon(TdIcons.chevronLeft, size: 18, color: colors.ink),
      ),
    );
  }
}

class _SportPill extends StatelessWidget {
  const _SportPill({required this.sport, required this.onTap});

  final Sport sport;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 36,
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
              child: Icon(_sportIcon(sport), size: 14, color: colors.onac),
            ),
            Text(
              sport.name,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            Icon(TdIcons.chevronDown, size: 14, color: colors.mut),
          ],
        ),
      ),
    );
  }

  static IconData _sportIcon(Sport sport) {
    if (sport.id == 'hiit') return TdIcons.timer;
    if (sport.id.contains('cycling') || sport.id == 'spin_bike') {
      return TdIcons.bike;
    }
    if (sport.id.contains('rowing')) return TdIcons.waves;
    return switch (sport.family) {
      SportFamily.distance => TdIcons.footprints,
      SportFamily.indoorCardio => TdIcons.activity,
      SportFamily.strengthIntervals => TdIcons.dumbbell,
      SportFamily.mindBody => TdIcons.flower2,
      SportFamily.games => TdIcons.trophy,
      SportFamily.other => TdIcons.activity,
    };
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
        ? ReadyCopy.noStrap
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
