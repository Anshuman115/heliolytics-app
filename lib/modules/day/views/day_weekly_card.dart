// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/modules/day/views/day_bars.dart';

/// The load card: the caption and period control, the bars of the selected
/// range and their labels. A range without a trend replaces the chart with its
/// message.
class DayWeeklyCard extends StatelessWidget {
  const DayWeeklyCard({super.key, required this.controller});

  final DayController controller;

  static String _caption(TrendPeriod period) => switch (period) {
    TrendPeriod.month => '30-DAY LOAD',
    TrendPeriod.sixMonths => '6-MONTH LOAD',
    _ => 'WEEKLY LOAD',
  };

  static String _pillLabel(TrendPeriod period) => switch (period) {
    TrendPeriod.month => 'M',
    TrendPeriod.sixMonths => '6M',
    _ => 'W',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    return Obx(() {
      final period = controller.period.value;
      return TdCard(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp18,
          vertical: TdSize.sp10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp6,
          children: [
            Row(
              children: [
                Text(
                  _caption(period),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp3,
                  children: [
                    for (final option in DayController.periods)
                      _PeriodPill(
                        label: _pillLabel(option),
                        active: option == period,
                        onTap: () => controller.selectPeriod(option),
                      ),
                  ],
                ),
              ],
            ),
            ..._body(colors, state, period),
          ],
        ),
      );
    });
  }

  List<Widget> _body(TdColors colors, DayPageState state, TrendPeriod period) {
    if (period != TrendPeriod.week) {
      return _rangeBody(colors, period);
    }
    if (state == DayPageState.noTrend) return const [_EmptyTrend()];
    return [
      if (state == DayPageState.needsProfile)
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
      _DayLabels(initials: controller.weeklyDayInitials),
    ];
  }

  /// The M and 6M body: the range bars with their first and last day, or the
  /// loading, failed or empty message.
  List<Widget> _rangeBody(TdColors colors, TrendPeriod period) {
    switch (controller.periodStatus.value) {
      case LoadStatus.loading:
        return const [_EmptyTrend(title: 'Loading…', subtitle: null)];
      case LoadStatus.failed:
        return const [
          _EmptyTrend(
            title: "Couldn't load this range.",
            subtitle: 'Tap it again to retry.',
          ),
        ];
      case LoadStatus.ready:
        break;
    }
    final range = controller.periodRange;
    if (!controller.periodHasTrend || range == null) {
      return const [_EmptyTrend(subtitle: 'Load builds over time.')];
    }
    return [
      DayBars(
        values: controller.periodBars,
        barWidth: period == TrendPeriod.month ? TdSize.sp6 : TdSize.sp16,
        minHeight: TdSize.sp16,
        barColor: colors.dim,
      ),
      _RangeLabels(from: range.from, to: range.to),
    ];
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      selected: active,
      onTap: onTap,
      child: Container(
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
      ),
    );
  }
}

class _RangeLabels extends StatelessWidget {
  const _RangeLabels({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      color: colors.mut,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(from, style: style),
        Text(to, style: style),
      ],
    );
  }
}

class _EmptyTrend extends StatelessWidget {
  const _EmptyTrend({
    this.title = 'No trend data yet.',
    this.subtitle = 'Load builds over the week.',
  });

  final String title;
  final String? subtitle;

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
              title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwSemibold,
                color: colors.mut,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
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
