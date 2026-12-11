// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

/// The Each rep and Rest steppers of the interval frame.
class ReadyIntervalSteppers extends StatelessWidget {
  const ReadyIntervalSteppers({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final meters = controller.intervalRepDistanceM;
    final seconds = controller.intervalRepSec;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp4,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          _StepRow(
            label: ReadyCopy.eachRep,
            value: meters != null
                ? '$meters m'
                : seconds != null
                ? '$seconds ${ReadyCopy.seconds}'
                : ReadyCopy.empty,
            onMinus: () => controller.stepIntervalRepDistance(-1),
            onPlus: () => controller.stepIntervalRepDistance(1),
          ),
          _StepRow(
            label: ReadyCopy.rest,
            value: '${controller.intervalRestSec} ${ReadyCopy.seconds}',
            onMinus: () => controller.stepIntervalRest(-1),
            onPlus: () => controller.stepIntervalRest(1),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 52,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwSemibold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
          _StepButton(icon: TdIcons.minus, onTap: onMinus),
          SizedBox(
            width: 54,
            child: Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 20 / TdSize.fsTitleSm,
              ),
            ),
          ),
          _StepButton(icon: TdIcons.plus, onTap: onPlus),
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
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors.well, shape: BoxShape.circle),
        child: Icon(icon, size: 16, color: colors.ink),
      ),
    );
  }
}
