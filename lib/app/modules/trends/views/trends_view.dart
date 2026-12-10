// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/recovery_trend_view.dart';
import 'package:heliolytics/app/modules/trends/views/sleep_trend_view.dart';
import 'package:heliolytics/app/modules/trends/views/stress_trend_view.dart';

/// The Trends page frame: top bar, metric switcher, period control, the
/// selected metric body and the bottom nav.
class TrendsView extends GetView<TrendsController> {
  const TrendsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: ColoredBox(
        color: context.td.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Obx(
            () => Column(
              spacing: TdSize.sp10,
              children: [
                const TdTopBar(
                  kind: TopBarKind.trendsEntries,
                  title: 'Trends',
                  status: '30 days',
                ),
                _MetricSwitcher(controller: controller),
                _PeriodControl(controller: controller),
                Expanded(child: _body()),
                const TdNav(active: NavTab.trends),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (controller.metric.value) {
    TrendsMetric.recovery => RecoveryTrendView(controller: controller),
    TrendsMetric.sleep => SleepTrendView(controller: controller),
    TrendsMetric.stress => StressTrendView(controller: controller),
  };
}

class _MetricSwitcher extends StatelessWidget {
  const _MetricSwitcher({required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    const recoveryChips = <(TrendsMetric?, String)>[
      (TrendsMetric.recovery, 'Recovery'),
      (TrendsMetric.sleep, 'Sleep'),
      (TrendsMetric.stress, 'Stress'),
    ];
    const stressChips = <(TrendsMetric?, String)>[
      (TrendsMetric.sleep, 'Sleep'),
      (TrendsMetric.stress, 'Stress'),
      (null, 'HRV'),
    ];
    final chips = controller.metric.value == TrendsMetric.stress
        ? stressChips
        : recoveryChips;
    return SizedBox(
      height: 31,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const _Arrow(icon: TdIcons.chevronLeft),
          for (final (metric, label) in chips) _chip(context, metric, label),
          const _Arrow(icon: TdIcons.chevronRight),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, TrendsMetric? metric, String label) {
    final td = context.td;
    final selected = metric != null && controller.metric.value == metric;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: selected || metric == null
          ? null
          : () => controller.selectMetric(metric),
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp7,
          horizontal: TdSize.sp12,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? td.navon : td.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
            color: selected ? td.ac : td.mut,
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      width: TdSize.sp28,
      height: TdSize.sp28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Icon(icon, size: TdSize.sp14, color: td.mut),
    );
  }
}

class _PeriodControl extends StatelessWidget {
  const _PeriodControl({required this.controller});

  final TrendsController controller;

  static const _periods = [
    (TrendPeriod.day, 'Day'),
    (TrendPeriod.week, 'W'),
    (TrendPeriod.month, 'M'),
    (TrendPeriod.sixMonths, '6M'),
  ];

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: TdSize.sp40,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp4,
        children: [
          for (final (period, label) in _periods)
            Expanded(child: _tile(context, period, label)),
          Expanded(child: _yearTile(context)),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, TrendPeriod period, String label) {
    final td = context.td;
    final selected = controller.period.value == period;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: selected ? null : () => controller.selectPeriod(period),
      child: Container(
        height: TdSize.sp32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? td.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBody,
            fontWeight: TdWeight.fwBold,
            color: selected ? td.card : td.mut,
          ),
        ),
      ),
    );
  }

  Widget _yearTile(BuildContext context) {
    final td = context.td;
    return Container(
      height: TdSize.sp32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rMd),
      ),
      child: Text(
        'Y',
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsBody,
          fontWeight: TdWeight.fwBold,
          color: td.ink,
        ),
      ),
    );
  }
}
