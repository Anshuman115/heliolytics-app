// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_plan_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_copy.dart';

/// The sleep need steps the scale under the value draws, 7h to 9h by 15
/// minutes.
const List<int> _needStepsMin = [420, 435, 450, 465, 480, 495, 510, 525, 540];

/// The wake time sheet: the three targets, the hour and minute wheels, the
/// lights out result and the save.
class SleepPlanWakeSheet extends StatelessWidget {
  const SleepPlanWakeSheet({super.key, required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. Every read of the draft sits in this Obx, so the
  /// wheels, the tiles, the lights out result and Save redraw as it changes.
  Widget _sheet(BuildContext context) {
    final td = context.td;
    final draft = _draftTime(controller);
    final saving = controller.saving.value;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeEditWake,
            child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 432,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp12,
              TdSize.sp20,
              36,
            ),
            decoration: BoxDecoration(
              color: td.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                const _SheetCaption(SleepPlanCopy.wakeTime),
                _Targets(controller: controller),
                _Wheels(
                  time: draft,
                  onHour: (hour) => _setHour(controller, draft, hour),
                  onMinute: (minute) => _setMinute(controller, draft, minute),
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    Icon(TdIcons.moon, size: 16, color: td.acx),
                    Text(
                      '${SleepPlanCopy.lightsOut} '
                      '${controller.draftBedtime ?? SleepPlanCopy.missing}',
                      style: _sans(
                        weight: TdWeight.fwBold,
                        height: 18 / TdSize.fsBody,
                      ),
                    ),
                    if (controller.targetMin != null)
                      TdPill(
                        label: SleepPlanCopy.targetChip(
                          SleepPlanCopy.hoursMinutes(controller.targetMin!),
                          goal:
                              controller.targetSource == SleepTargetSource.goal,
                        ),
                        tone: PillTone.well,
                        size: PillSize.compact,
                      ),
                  ],
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    Expanded(
                      child: _SheetButton(
                        label: SleepPlanCopy.cancel,
                        fill: td.well,
                        color: td.ink,
                        onTap: controller.closeEditWake,
                      ),
                    ),
                    Expanded(
                      child: _SheetButton(
                        label: saving
                            ? SleepPlanCopy.saving
                            : SleepPlanCopy.save,
                        icon: saving ? TdIcons.loader : TdIcons.check,
                        fill: td.ac,
                        color: td.onac,
                        onTap: controller.canSave
                            ? () => controller.saveWake()
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Targets extends StatelessWidget {
  const _Targets({required this.controller});

  final SleepPlanController controller;

  static const Map<WakeTarget, String> _labels = {
    WakeTarget.weekdays: SleepPlanCopy.weekdays,
    WakeTarget.weekend: SleepPlanCopy.weekend,
    WakeTarget.everyDay: SleepPlanCopy.everyDay,
  };

  @override
  Widget build(BuildContext context) => Obx(() => _tiles(context));

  Widget _tiles(BuildContext context) {
    final td = context.td;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        children: [
          for (final target in WakeTarget.values)
            Expanded(
              child: TdTap(
                onTap: () => controller.selectWakeTarget(target),
                child: Container(
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: controller.wakeTarget.value == target
                        ? td.ink
                        : null,
                    borderRadius: BorderRadius.circular(TdSize.rMd),
                  ),
                  child: Text(
                    _labels[target]!,
                    style: _sans(
                      size: TdSize.fsLabel,
                      weight: TdWeight.fwBold,
                      color: controller.wakeTarget.value == target
                          ? td.card
                          : td.mut,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Wheels extends StatelessWidget {
  const _Wheels({
    required this.time,
    required this.onHour,
    required this.onMinute,
  });

  final String time;
  final ValueChanged<int> onHour;
  final ValueChanged<int> onMinute;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final parts = time.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return SizedBox(
      height: 200,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 100,
            child: _Wheel(
              values: [
                for (var index = -2; index <= 2; index++) (hour + index) % 24,
              ],
              label: (value) => value.toString().padLeft(2, '0'),
              onPick: onHour,
            ),
          ),
          SizedBox(
            width: 21,
            child: Center(
              child: Text(
                ':',
                style: _sans(
                  size: TdSize.fsNum28,
                  weight: TdWeight.fwBold,
                  height: 36 / TdSize.fsNum28,
                  color: td.ink,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 100,
            child: _Wheel(
              values: [
                for (var index = -2; index <= 2; index++)
                  (minute + index * 5 + 60) % 60,
              ],
              label: (value) => value.toString().padLeft(2, '0'),
              onPick: onMinute,
            ),
          ),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.values,
    required this.label,
    required this.onPick,
  });

  final List<int> values;
  final String Function(int value) label;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      children: [
        for (var index = 0; index < values.length; index++)
          TdTap(
            onTap: () => onPick(values[index]),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: index == 2 ? td.well : null,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Text(
                label(values[index]),
                style: switch ((index - 2).abs()) {
                  0 => _sans(
                    size: TdSize.fsNum28,
                    weight: TdWeight.fwBold,
                    height: 36 / TdSize.fsNum28,
                  ),
                  1 => _sans(
                    size: TdSize.fsValueLg,
                    weight: TdWeight.fwMedium,
                    height: 27 / TdSize.fsValueLg,
                    color: td.mut,
                  ),
                  _ => _sans(
                    size: TdSize.fsTitle,
                    weight: TdWeight.fwMedium,
                    height: 22 / TdSize.fsTitle,
                    color: td.dim,
                  ),
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// The sleep need sheet: the stepper, the 7h to 9h scale, the two source
/// chips and the save.
class SleepPlanNeedSheet extends StatelessWidget {
  const SleepPlanNeedSheet({super.key, required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. Every read of the draft sits in this Obx, so the
  /// value, the scale and Save redraw as the need changes.
  Widget _sheet(BuildContext context) {
    final td = context.td;
    final draft = controller.draftNeedMin.value;
    final ageDefault = controller.ageDefaultMin;
    // The age default is the server's to count: it is known only while the
    // profile's need comes from the age.
    final shown = draft ?? ageDefault;
    final isAge = draft == null || draft == ageDefault;
    final need =
        shown ?? controller.needMin ?? SleepPlanController.fallbackNeedMin;
    final step = _stepIndex(need);
    final saving = controller.saving.value;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeEditNeed,
            child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 372,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp12,
              TdSize.sp20,
              101,
            ),
            decoration: BoxDecoration(
              color: td.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                const _SheetCaption(SleepPlanCopy.sleepNeed),
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      TdStepper(
                        icon: TdIcons.minus,
                        onTap: step == 0
                            ? null
                            : () => controller.selectNeed(
                                _needStepsMin[step - 1],
                              ),
                        size: 44,
                        iconSize: 20,
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            shown == null
                                ? SleepPlanCopy.fromYourAgeChip
                                : SleepPlanCopy.hoursMinutes(shown),
                            style: _sans(
                              size: shown == null
                                  ? TdSize.fsValue
                                  : TdSize.fsNum48,
                              weight: TdWeight.fwBold,
                              height: shown == null ? null : 48 / TdSize.fsNum48,
                            ),
                          ),
                        ),
                      ),
                      TdStepper(
                        icon: TdIcons.plus,
                        onTap: step == _needStepsMin.length - 1
                            ? null
                            : () => controller.selectNeed(
                                _needStepsMin[step + 1],
                              ),
                        size: 44,
                        iconSize: 20,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var index = 0; index < _needStepsMin.length; index++)
                        TdTap(
                          label: SleepPlanCopy.hoursMinutes(
                            _needStepsMin[index],
                          ),
                          onTap: () =>
                              controller.selectNeed(_needStepsMin[index]),
                          child: Container(
                            width: index == step && shown != null ? 10 : 8,
                            height: _tickHeight(index),
                            decoration: BoxDecoration(
                              color: index == step && shown != null
                                  ? td.ac
                                  : td.well,
                              borderRadius: BorderRadius.circular(TdSize.rXs),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _ScaleLabel(SleepPlanCopy.hours(7)),
                      _ScaleLabel(SleepPlanCopy.hours(8)),
                      _ScaleLabel(SleepPlanCopy.hours(9)),
                    ],
                  ),
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    // A note on where the shown need comes from, not a button.
                    if (isAge && shown != null) ...[
                      Icon(TdIcons.cake, size: 16, color: td.mut),
                      Text(
                        SleepPlanCopy.fromYourAgeChip,
                        style: _sans(color: td.mut),
                      ),
                    ],
                    TdPill(
                      label: SleepPlanCopy.useAgeDefault,
                      icon: TdIcons.rotateCcw,
                      tone: PillTone.well,
                      onTap: controller.useAgeDefault,
                    ),
                  ],
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    Expanded(
                      child: _SheetButton(
                        label: SleepPlanCopy.cancel,
                        fill: td.well,
                        color: td.ink,
                        onTap: controller.closeEditNeed,
                      ),
                    ),
                    Expanded(
                      child: _SheetButton(
                        label: saving
                            ? SleepPlanCopy.saving
                            : SleepPlanCopy.save,
                        icon: saving ? TdIcons.loader : TdIcons.check,
                        fill: td.ac,
                        color: td.onac,
                        onTap: controller.canSave
                            ? () => controller.saveNeed()
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScaleLabel extends StatelessWidget {
  const _ScaleLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: _sans(size: TdSize.fsCaption, color: context.td.mut),
    );
  }
}

class _SheetCaption extends StatelessWidget {
  const _SheetCaption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: _sans(
        size: TdSize.fsCaption,
        weight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: 1.3,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.fill,
    required this.color,
    this.icon,
    this.onTap,
  });

  final String label;
  final Color fill;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            if (icon != null) Icon(icon, size: 18, color: color),
            Text(
              label,
              style: _sans(
                size: TdSize.fsTitleSm,
                weight: TdWeight.fwBold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int _stepIndex(int minutes) {
  var closest = 0;
  for (var index = 0; index < _needStepsMin.length; index++) {
    if ((_needStepsMin[index] - minutes).abs() <
        (_needStepsMin[closest] - minutes).abs()) {
      closest = index;
    }
  }
  return closest;
}

double _tickHeight(int index) {
  if (index == 2) return 44;
  if (index == 0 || index == _needStepsMin.length - 1) return 30;
  if (index == 4) return 30;
  return 22;
}

String _draftTime(SleepPlanController controller) {
  final draft = controller.draftWake.value;
  return draft.isEmpty ? SleepPlanController.defaultWake : draft;
}

void _setHour(SleepPlanController controller, String time, int hour) {
  final minute = time.split(':').last;
  controller.setDraftWake('${hour.toString().padLeft(2, '0')}:$minute');
}

void _setMinute(SleepPlanController controller, String time, int minute) {
  final hour = time.split(':').first;
  controller.setDraftWake('$hour:${minute.toString().padLeft(2, '0')}');
}

TextStyle _sans({
  double size = TdSize.fsBody,
  FontWeight weight = TdWeight.fwRegular,
  Color? color,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);
