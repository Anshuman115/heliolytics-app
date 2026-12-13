// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_copy.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_toast.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_header.dart';

/// Strap › Phone alert options › Buzz patterns: the app buzz presets, the
/// custom pattern row, a test buzz and Save.
class BuzzPatternsView extends GetView<PhoneAlertOptionsController> {
  const BuzzPatternsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final failed = state == PhoneAlertPageState.failed;
      final loading = state == PhoneAlertPageState.loading;
      final preset = controller.appBuzz.value ?? AppBuzzPreset.double;
      return DayTone(
        state: failed ? TdDayState.off : TdDayState.on,
        child: Stack(
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  const PhoneAlertHeader(
                    title: PhoneAlertOptionsCopy.buzzPatterns,
                    actionIcon: TdIcons.bell,
                  ),
                  if (loading)
                    const _PatternsLoading()
                  else if (failed)
                    _PatternsFailed(controller: controller)
                  else ...[
                    SizedBox(
                      height: TdSize.fsNum56,
                      child: Text(
                        PhoneAlertOptionsCopy.presetHero(preset.wireName),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsNum56,
                          fontWeight: TdWeight.fwBold,
                          color: context.td.ink,
                          height: 1,
                        ),
                      ),
                    ),
                    Row(
                      spacing: TdSize.sp10,
                      children: [
                        const TdPill(
                          label: PhoneAlertOptionsCopy.appBuzz,
                          icon: TdIcons.bell,
                        ),
                        Expanded(
                          child: Text(
                            PhoneAlertOptionsCopy.presetLine(preset.wireName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsLabel,
                              fontWeight: TdWeight.fwRegular,
                              color: context.td.mut,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _PresetsCard(controller: controller, selected: preset),
                    _CustomRow(controller: controller, selected: preset),
                    const Spacer(),
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        Expanded(
                          child: TdButton(
                            label: PhoneAlertOptionsCopy.testNow,
                            icon: TdIcons.play,
                            kind: ButtonKind.secondary,
                            onPressed: controller.testing.value
                                ? null
                                : controller.testNow,
                          ),
                        ),
                        Expanded(
                          child: TdButton(
                            label: PhoneAlertOptionsCopy.save,
                            icon: TdIcons.check,
                            onPressed: controller.saving.value
                                ? null
                                : controller.save,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (state == PhoneAlertPageState.buzzFailed ||
                state == PhoneAlertPageState.saveFailed ||
                state == PhoneAlertPageState.saved)
              Positioned(
                left: TdSize.sp20,
                right: TdSize.sp20,
                bottom: 78,
                child: PhoneAlertToast(
                  icon: state == PhoneAlertPageState.saved
                      ? TdIcons.check
                      : TdIcons.triangleAlert,
                  label: state == PhoneAlertPageState.buzzFailed
                      ? PhoneAlertOptionsCopy.buzzDidNotPlayToast
                      : (state == PhoneAlertPageState.saved
                            ? PhoneAlertOptionsCopy.savedToast
                            : PhoneAlertOptionsCopy.couldNotSaveToast),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _PresetsCard extends StatelessWidget {
  const _PresetsCard({required this.controller, required this.selected});

  final PhoneAlertOptionsController controller;
  final AppBuzzPreset selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    const presets = [
      AppBuzzPreset.single,
      AppBuzzPreset.double,
      AppBuzzPreset.triple,
      AppBuzzPreset.long,
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            children: [
              Text(
                PhoneAlertOptionsCopy.presets,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                PhoneAlertOptionsCopy.pickOne,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          for (var row = 0; row < presets.length; row += 2)
            Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: _PresetTile(
                    controller: controller,
                    preset: presets[row],
                    selected: presets[row] == selected,
                  ),
                ),
                Expanded(
                  child: _PresetTile(
                    controller: controller,
                    preset: presets[row + 1],
                    selected: presets[row + 1] == selected,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.controller,
    required this.preset,
    required this.selected,
  });

  final PhoneAlertOptionsController controller;
  final AppBuzzPreset preset;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final label = switch (preset) {
      AppBuzzPreset.single => PhoneAlertOptionsCopy.single,
      AppBuzzPreset.double => PhoneAlertOptionsCopy.doubleBuzz,
      AppBuzzPreset.triple => PhoneAlertOptionsCopy.triple,
      AppBuzzPreset.long => PhoneAlertOptionsCopy.longBuzz,
      AppBuzzPreset.custom => PhoneAlertOptionsCopy.customPattern,
    };
    final pattern = controller.patternFor(preset);
    final steps = pattern?.onOffMs ?? const <int>[];
    final onSteps = <int>[for (var i = 0; i < steps.length; i += 2) steps[i]];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.setAppBuzz(preset),
      child: Container(
        height: 92,
        padding: const EdgeInsets.all(TdSize.sp14),
        decoration: BoxDecoration(
          color: selected ? colors.ac : colors.well,
          borderRadius: BorderRadius.circular(TdSize.rChip),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp16,
          children: [
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: selected ? colors.onac : colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            Row(
              spacing: TdSize.sp6,
              children: [
                for (final _ in onSteps)
                  Container(
                    width: switch (preset) {
                      AppBuzzPreset.single => 34.0,
                      AppBuzzPreset.double => 22.0,
                      AppBuzzPreset.triple => 14.0,
                      AppBuzzPreset.long => 96.0,
                      AppBuzzPreset.custom => 22.0,
                    },
                    height: 12,
                    decoration: BoxDecoration(
                      color: selected ? colors.onac : colors.dg,
                      borderRadius: BorderRadius.circular(TdSize.rSm),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomRow extends StatelessWidget {
  const _CustomRow({required this.controller, required this.selected});

  final PhoneAlertOptionsController controller;
  final AppBuzzPreset selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final onMs = controller.options.value?.appBuzz?.customOnMs ?? 300;
    final offMs = controller.options.value?.appBuzz?.customOffMs ?? 600;
    final isCustom = selected == AppBuzzPreset.custom;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.setAppBuzz(AppBuzzPreset.custom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp18,
          TdSize.sp14,
          TdSize.sp18,
          TdSize.sp14,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Icon(TdIcons.slidersHorizontal, size: 20, color: colors.acx),
            Text(
              PhoneAlertOptionsCopy.customPattern,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            const Spacer(),
            Text(
              PhoneAlertOptionsCopy.customSteps(onMs, offMs),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: isCustom ? colors.acx : colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
            Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

class _PatternsLoading extends StatelessWidget {
  const _PatternsLoading();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar(double w, double h, double r) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: colors.dl,
        borderRadius: BorderRadius.circular(r),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        bar(220, 48, TdSize.rTile),
        bar(150, 24, TdSize.rLg),
        Container(
          height: 180,
          padding: const EdgeInsets.all(TdSize.sp18),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            spacing: TdSize.sp12,
            children: [
              Row(
                children: [
                  Expanded(child: bar(139, 92, TdSize.rChip)),
                  const SizedBox(width: TdSize.sp10),
                  Expanded(child: bar(139, 92, TdSize.rChip)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PatternsFailed extends StatelessWidget {
  const _PatternsFailed({required this.controller});

  final PhoneAlertOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
            ),
          ),
          Text(
            PhoneAlertOptionsCopy.couldNotLoad,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 28 / TdSize.fsH3,
            ),
          ),
          Text(
            PhoneAlertOptionsCopy.optionsDidNotArrive,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          TdButton(
            label: PhoneAlertOptionsCopy.retry,
            icon: TdIcons.refreshCw,
            onPressed: controller.load,
          ),
        ],
      ),
    );
  }
}
