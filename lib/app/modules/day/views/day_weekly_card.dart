// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/app/modules/day/views/day_bars.dart';

/// The weekly load card: the caption and period control, seven bars and their
/// weekday initials. The no-trend state replaces the chart with its message.
class DayWeeklyCard extends StatelessWidget {
  const DayWeeklyCard({super.key, required this.controller});

  final DayController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            children: [
              Text(
                'WEEKLY LOAD',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                ),
              ),
              const Spacer(),
              const _PeriodControl(),
            ],
          ),
          if (state == DayPageState.noTrend)
            const _EmptyTrend()
          else if (state == DayPageState.needsProfile)
            DayBars(
              values: controller.weeklyBars,
              barWidth: TdSize.sp26,
              chartHeight: TdSize.sp40 + TdSize.sp14,
              minHeight: TdSize.sp28,
              maxHeight: TdSize.sp40 + TdSize.sp12,
              barColor: colors.dim,
            )
          else
            DayBars(
              values: controller.weeklyBars,
              barWidth: TdSize.sp26,
              minHeight: TdSize.sp16,
              barColor: colors.dim,
            ),
          if (state != DayPageState.noTrend)
            _DayLabels(initials: controller.weeklyDayInitials),
        ],
      ),
    );
  }
}

class _PeriodControl extends StatelessWidget {
  const _PeriodControl();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp3,
      children: [
        _PeriodPill(label: 'W', active: true),
        _PeriodPill(label: 'M'),
        _PeriodPill(label: '6M'),
      ],
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({required this.label, this.active = false});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp9,
        vertical: TdSize.sp4,
      ),
      decoration: BoxDecoration(
        color: active ? colors.ac : null,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwBold,
          color: active ? colors.onac : colors.mut,
        ),
      ),
    );
  }
}

class _EmptyTrend extends StatelessWidget {
  const _EmptyTrend();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp4,
          children: [
            Text(
              'No trend data yet.',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwSemibold,
                color: colors.mut,
              ),
            ),
            Text(
              'Load builds over the week.',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: colors.dim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayLabels extends StatelessWidget {
  const _DayLabels({required this.initials});

  final List<String> initials;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final initial in initials)
          SizedBox(
            width: TdSize.sp26,
            child: Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
