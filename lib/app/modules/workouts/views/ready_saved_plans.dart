// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

/// The SAVED caption, the sport's saved plan chips and the Save entry.
class ReadySavedPlans extends StatelessWidget {
  const ReadySavedPlans({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final saved = controller.state == ReadyPageState.intervalsSaved;
    final plans = saved
        ? controller.plansForSport.take(2)
        : controller.plansForSport;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: TdSize.sp4),
                  child: Text(
                    ReadyCopy.saved,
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
              ),
              Text(
                saved
                    ? ReadyCopy.savedOfLimit(
                        controller.savedPlanCount,
                        ReadyController.planLimit,
                      )
                    : ReadyCopy.upToPlans,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final plan in plans)
              _PlanChip(
                plan: plan,
                selected: saved && plan.id == controller.selectedPlanId,
                onTap: () => controller.applyPlan(plan),
              ),
            if (!saved) _SaveChip(onTap: controller.openSavePlan),
          ],
        ),
      ],
    );
  }
}

class _PlanChip extends StatelessWidget {
  const _PlanChip({
    required this.plan,
    required this.onTap,
    this.selected = false,
  });

  final IntervalPlan plan;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        decoration: BoxDecoration(
          color: selected ? colors.ac : colors.card,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            Icon(
              TdIcons.repeat,
              size: 14,
              color: selected ? colors.onac : colors.acx,
            ),
            Text(
              plan.name,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: selected ? colors.onac : colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveChip extends StatelessWidget {
  const _SaveChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        decoration: BoxDecoration(
          border: Border.all(color: colors.acx, width: 1),
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            Icon(TdIcons.bookmarkPlus, size: 14, color: colors.acx),
            Text(
              ReadyCopy.save,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.acx,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
