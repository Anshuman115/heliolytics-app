// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_grab_handle.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';

/// The reps and weight sheet that saves a strength set.
class LiveModesLogSheet extends StatelessWidget {
  const LiveModesLogSheet({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 400,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp10,
        TdSize.sp20,
        TdSize.sp22,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
          bottom: Radius.circular(TdSize.rScreen),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          const Center(child: TdGrabHandle()),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              Text(
                LiveModesCopy.setDoneTitle(controller.setsDone),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsH3,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 28 / TdSize.fsH3,
                ),
              ),
              Text(
                LiveModesCopy.fromLastSet,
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
          _Stepper(
            label: LiveModesCopy.repsLabel,
            value: '${controller.logReps.value ?? 0}',
            onLess: () =>
                controller.setLogReps((controller.logReps.value ?? 0) - 1),
            onMore: () =>
                controller.setLogReps((controller.logReps.value ?? 0) + 1),
          ),
          _Stepper(
            label: LiveModesCopy.weight,
            value: '${controller.logKg.value ?? 0}',
            unit: LiveModesCopy.kg,
            onLess: () =>
                controller.setLogKg((controller.logKg.value ?? 0) - 1),
            onMore: () =>
                controller.setLogKg((controller.logKg.value ?? 0) + 1),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: TdButton(
                  label: LiveModesCopy.skip,
                  kind: ButtonKind.secondary,
                  onPressed: controller.closeLog,
                ),
              ),
              Expanded(
                child: TdButton(
                  label: LiveModesCopy.save,
                  icon: TdIcons.check,
                  onPressed: controller.saveSet,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
    this.unit,
  });

  final String label;
  final String value;
  final String? unit;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp12,
        vertical: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ),
          _StepButton(icon: TdIcons.minus, onTap: onLess),
          SizedBox(
            width: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp3,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum30,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -1,
                    height: 38 / TdSize.fsNum30,
                  ),
                ),
                if (unit != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: TdSize.sp5),
                    child: Text(
                      unit!,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _StepButton(icon: TdIcons.plus, onTap: onMore),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rChip),
        ),
        child: Icon(icon, size: 18, color: colors.ink),
      ),
    );
  }
}
