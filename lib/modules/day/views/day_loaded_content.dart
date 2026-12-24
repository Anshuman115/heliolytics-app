// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/modules/day/views/day_activities_card.dart';
import 'package:heliolytics/modules/day/views/day_copy.dart';
import 'package:heliolytics/modules/day/views/day_hero_card.dart';
import 'package:heliolytics/modules/day/views/day_weekly_card.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// The loaded family of the Day screen: hero, signals, metric entries, the
/// activities card and the weekly chart. The state picks the variants.
class DayLoadedContent extends StatelessWidget {
  const DayLoadedContent({super.key, required this.controller});

  final DayController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws the card.
  Widget _content(BuildContext context) {
    final state = controller.pageState;
    final hrMissing = state == DayPageState.hrMissing;
    final note = switch (state) {
      DayPageState.needsProfile => DayCopy.needsProfileNote,
      DayPageState.noActivities => DayCopy.noActivitiesNote,
      DayPageState.noTrend => DayCopy.noTrendNote,
      DayPageState.loaded || DayPageState.pastDay => controller.note,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: hrMissing ? TdSize.sp6 : TdSize.sp5,
      children: [
        DayHeroCard(controller: controller),
        _Signals(controller: controller),
        _MetricEntries(dayKey: controller.dayKey),
        if (hrMissing) const _HrNote(),
        DayActivitiesCard(controller: controller),
        DayWeeklyCard(controller: controller),
        if (note != null) TdHandNote(note),
      ],
    );
  }
}

class _Signals extends StatelessWidget {
  const _Signals({required this.controller});

  final DayController controller;

  @override
  Widget build(BuildContext context) {
    final missing = controller.hrMissing.value;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: missing
              ? _MissingSignal(
                  label: 'ZONES 1–3',
                  value: controller.zonesLowText,
                )
              : TdSignal(label: 'ZONES 1–3', value: controller.zonesLowText),
        ),
        Expanded(
          child: missing
              ? _MissingSignal(
                  label: 'ZONES 4–5',
                  value: controller.zonesHighText,
                )
              : TdSignal(label: 'ZONES 4–5', value: controller.zonesHighText),
        ),
        Expanded(
          child: TdSignal(label: 'STEPS', value: controller.stepsText ?? '—'),
        ),
        Expanded(
          child: TdSignal(label: 'KCAL', value: controller.kcalText ?? '—'),
        ),
      ],
    );
  }
}

/// The OpenPencil outlines a zone tile whose heart rate is missing, with the zero
/// duration in `dim`; the shared Signal always draws a dash for that tone.
class _MissingSignal extends StatelessWidget {
  const _MissingSignal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp10,
        TdSize.sp9,
        TdSize.sp1,
        TdSize.sp8,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TdSize.rTile),
        border: Border.all(
          color: colors.df,
          width: TdSize.rHair,
          strokeAlign: BorderSide.strokeAlignCenter,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp2,
        children: [
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsValue,
              fontWeight: TdWeight.fwBold,
              color: colors.dim,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricEntries extends StatelessWidget {
  const _MetricEntries({required this.dayKey});

  /// The day the page shows; every metric page but Goals opens on it.
  final String dayKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp4,
      children: [
        Expanded(
          child: _MetricEntry(
            'Steps',
            onTap: () => Get.toNamed<void>(Routes.steps(dayKey)),
          ),
        ),
        if (!releaseHidden(Routes.healthHeartPoints))
          Expanded(
            child: _MetricEntry(
              'Heart pts',
              onTap: () => Get.toNamed<void>(Routes.heartPoints(dayKey)),
            ),
          ),
        if (!releaseHidden(Routes.healthActiveMinutes))
          Expanded(
            child: _MetricEntry(
              'Active min',
              onTap: () => Get.toNamed<void>(Routes.activeMinutes(dayKey)),
            ),
          ),
        Expanded(
          child: _MetricEntry(
            'Distance',
            onTap: () => Get.toNamed<void>(Routes.distance(dayKey)),
          ),
        ),
        Expanded(
          child: _MetricEntry(
            'Goals',
            onTap: () => Get.toNamed<void>(Routes.goals),
          ),
        ),
      ],
    );
  }
}

/// The OpenPencil's compact metric entry: a 62.5 px well pill, tighter than the
/// shared pill's 12 px horizontal padding.
class _MetricEntry extends StatelessWidget {
  const _MetricEntry(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp2,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}

class _HrNote extends StatelessWidget {
  const _HrNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp2),
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Icon(TdIcons.triangleAlert, size: TdSize.sp13, color: colors.acx),
          Text(
            'Heart-rate detail missing · zones 0:00',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}
