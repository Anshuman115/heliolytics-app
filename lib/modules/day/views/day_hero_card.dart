// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/modules/day/views/day_bars.dart';
import 'package:heliolytics/modules/day/views/day_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The load hero: the 30-day comparison, the baseline and the recover entry.
/// The needs-profile variant replaces the number and chart with the profile
/// prompt.
class DayHeroCard extends StatelessWidget {
  const DayHeroCard({super.key, required this.controller});

  final DayController controller;

  @override
  Widget build(BuildContext context) {
    return controller.pageState == DayPageState.needsProfile
        ? _ProfileHero(controller: controller)
        : _LoadHero(controller: controller);
  }
}

class _LoadHero extends StatelessWidget {
  const _LoadHero({required this.controller});

  final DayController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          DayHeroCaption(
            chip: switch (controller.loadChip) {
              DayLoadChip.bigDay => const _LoadChip('BIG DAY'),
              DayLoadChip.steady => const _LoadChip('STEADY'),
              null => null,
            },
            onInfo: controller.openStrainSheet,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp10,
            children: [
              Expanded(
                child: Text(
                  controller.loadText ?? '—',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum84,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -3,
                    height: 76 / TdSize.fsNum84,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              _Baseline(value: controller.baselineText),
            ],
          ),
          DayBars(values: controller.comparisonBars, barWidth: TdSize.sp6),
          _BarLabels(
            last: controller.isToday ? 'today' : controller.barsEndText,
          ),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.controller});

  final DayController controller;

  // OpenPencil sizes the placeholder and the button by hand; the values come from
  // token sums because the OpenPencil gives no single token for them.
  static const double _placeholderWidth = TdSize.sp64 * 2 + TdSize.sp32;
  static const double _placeholderHeight = TdSize.sp40 + TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          DayHeroCaption(
            chip: const _ProfileNeededChip(),
            onInfo: controller.openStrainSheet,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp10,
            children: [
              Container(
                width: _placeholderWidth,
                height: _placeholderHeight,
                decoration: BoxDecoration(
                  color: colors.dl,
                  borderRadius: BorderRadius.circular(TdSize.r8),
                ),
              ),
              const Spacer(),
              const _Baseline(value: null),
            ],
          ),
          TdTap(
            onTap: () async {
              await Get.toNamed<void>(Routes.profileEdit);
              await controller.load();
            },
            child: Container(
              height: TdSize.sp40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.user, size: TdSize.sp18, color: colors.onac),
                  Text(
                    'Open profile',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.onac,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            'Add birth date and sex.',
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

/// The caption row: `TRAINING LOAD`, an optional state chip and the info icon.
class DayHeroCaption extends StatelessWidget {
  const DayHeroCaption({
    super.key,
    this.chip,
    this.onInfo,
  });

  final Widget? chip;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      children: [
        Text(
          'TRAINING LOAD',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            color: colors.mut,
            letterSpacing: TdSize.lsCaps,
          ),
        ),
        if (chip != null) ...[const SizedBox(width: TdSize.sp8), chip!],
        const Spacer(),
        TdTap(
          label: DayCopy.aboutStrain,
          onTap: onInfo,
          child: Icon(TdIcons.info, size: TdSize.sp14, color: colors.mut),
        ),
      ],
    );
  }
}

/// The hero's accent chip: a 24 px pill with the activity mark.
class _LoadChip extends StatelessWidget {
  const _LoadChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp5,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp5,
        children: [
          Icon(TdIcons.activity, size: TdSize.sp13, color: colors.onac),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwBold,
              color: colors.onac,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileNeededChip extends StatelessWidget {
  const _ProfileNeededChip();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp5,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp5,
        children: [
          Icon(TdIcons.triangleAlert, size: TdSize.sp13, color: colors.acx),
          Text(
            'PROFILE NEEDED',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Baseline extends StatelessWidget {
  const _Baseline({required this.value});

  final String? value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp1,
      children: [
        Text(
          '30-DAY AVG',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            color: colors.mut,
            letterSpacing: TdSize.lsCaps,
          ),
        ),
        Text(
          value ?? '—',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsValue,
            fontWeight: TdWeight.fwBold,
            color: colors.mut,
          ),
        ),
      ],
    );
  }
}

class _BarLabels extends StatelessWidget {
  const _BarLabels({required this.last});

  /// Names the last bar: the day on the page.
  final String last;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      children: [
        Text(
          '30 days',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            color: colors.dim,
          ),
        ),
        const Spacer(),
        Text(
          last,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwSemibold,
            color: colors.mut,
          ),
        ),
      ],
    );
  }
}
