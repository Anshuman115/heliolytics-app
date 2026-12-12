// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_copy.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_group.dart';

/// The three choice groups: units, clock and week start.
class PreferencesChoicesCard extends StatelessWidget {
  const PreferencesChoicesCard({
    super.key,
    required this.controller,
    required this.loading,
  });

  final PreferencesController controller;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: loading
          ? const _ChoicesSkeleton()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp14,
              children: [
                PreferencesGroup(
                  caption: PreferencesCopy.unitsCaption,
                  value: controller.unitsSummaryLine,
                  labels: const [
                    PreferencesCopy.metric,
                    PreferencesCopy.imperial,
                  ],
                  selected: controller.imperial ? 1 : 0,
                  onSelect: (index) => controller.selectUnits(
                    PreferencesController.unitOptions[index],
                  ),
                ),
                PreferencesGroup(
                  caption: PreferencesCopy.timeCaption,
                  value: controller.clockPreview,
                  labels: const [
                    PreferencesCopy.time24,
                    PreferencesCopy.time12,
                  ],
                  selected: controller.hour24 ? 0 : 1,
                  onSelect: (index) => controller.selectTimeFormat(
                    PreferencesController.timeFormatOptions[index],
                  ),
                ),
                PreferencesGroup(
                  caption: PreferencesCopy.weekCaption,
                  value: PreferencesCopy.weekFull(controller.weekStart.value),
                  labels: const [
                    PreferencesCopy.weekMonday,
                    PreferencesCopy.weekSunday,
                    PreferencesCopy.weekSaturday,
                  ],
                  selected: PreferencesController.weekStartOptions.indexOf(
                    controller.weekStart.value,
                  ),
                  onSelect: (index) => controller.selectWeekStart(
                    PreferencesController.weekStartOptions[index],
                  ),
                ),
              ],
            ),
    );
  }
}

/// The loading card: each group's caption and segment as a skeleton.
class _ChoicesSkeleton extends StatelessWidget {
  const _ChoicesSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget pill() => Container(
      width: 70,
      height: 10,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
    );
    Widget block() => Container(
      height: 40,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp14,
      children: [
        for (var i = 0; i < 3; i++)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [pill(), block()],
          ),
      ],
    );
  }
}
