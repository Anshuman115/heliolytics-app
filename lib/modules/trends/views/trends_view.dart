// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/avg_hr_trend_view.dart';
import 'package:heliolytics/modules/trends/views/breath_trend_view.dart';
import 'package:heliolytics/modules/trends/views/efficiency_trend_view.dart';
import 'package:heliolytics/modules/trends/views/heart_rate_trend_view.dart';
import 'package:heliolytics/modules/trends/views/hrv_trend_view.dart';
import 'package:heliolytics/modules/trends/views/calories_trend_view.dart';
import 'package:heliolytics/modules/trends/views/in_bed_trend_view.dart';
import 'package:heliolytics/modules/trends/views/load_trend_view.dart';
import 'package:heliolytics/modules/trends/views/recovery_trend_view.dart';
import 'package:heliolytics/modules/trends/views/rhr_trend_view.dart';
import 'package:heliolytics/modules/trends/views/sleep_hrs_trend_view.dart';
import 'package:heliolytics/modules/trends/views/sleep_trend_view.dart';
import 'package:heliolytics/modules/trends/views/spo2_trend_view.dart';
import 'package:heliolytics/modules/trends/views/stress_trend_view.dart';
import 'package:heliolytics/modules/trends/views/temp_trend_view.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trends_shared_states.dart';
import 'package:heliolytics/modules/trends/views/unknown_metric_view.dart';
import 'package:heliolytics/modules/trends/views/year_trend_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Every metric of the switcher, in OpenPencil order. A null metric belongs to a row
/// another ticket owns; its chip is drawn but cannot be selected yet.
const List<(TrendsMetric?, String)> _metricOrder = [
  (TrendsMetric.recovery, 'Recovery'),
  (TrendsMetric.sleep, 'Sleep'),
  (TrendsMetric.stress, 'Stress'),
  (TrendsMetric.hrv, 'HRV'),
  (TrendsMetric.rhr, 'RHR'),
  (TrendsMetric.heartRate, 'Heart rate'),
  (TrendsMetric.spo2, 'SpO2'),
  (TrendsMetric.breath, 'Breath'),
  (TrendsMetric.temp, 'Temp'),
  (TrendsMetric.load, 'Load'),
  (TrendsMetric.calories, 'Calories'),
  (TrendsMetric.avgHr, 'Avg HR'),
  (TrendsMetric.efficiency, 'Efficiency'),
  (TrendsMetric.sleepHrs, 'Sleep hrs'),
  (TrendsMetric.inBed, 'In bed'),
];

/// How long a chosen chip or tile takes to fill.
const Duration _fillTime = Duration(milliseconds: 150);

/// The Trends page frame: top bar, metric switcher, period control, the
/// selected metric body and the bottom nav.
class TrendsView extends GetView<TrendsController> {
  const TrendsView({super.key, this.tag});

  @override
  final String? tag;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.unknownMetric.value) {
        return TrendsUnknownMetric(controller: controller);
      }
      final state = controller.screenState;
      final loading = state == TrendsScreenState.loading;
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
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
                child: Column(
                  spacing: TdSize.sp10,
                  children: [
                    TdTopBar(
                      kind: TopBarKind.trendsEntries,
                      title: TrendsCopy.pageTitle,
                      status: _status(state),
                      statusDotColor: _statusMuted(state)
                          ? context.td.dim
                          : null,
                      // The calendar opens Your week on the selected day.
                      // Tags and insights have no screen yet, so no tags
                      // entry is drawn; the info icon only on a frame that has
                      // an info sheet.
                      onRecaps: () => Get.toNamed<void>(
                        Routes.yourWeekFor(controller.dayKey.value),
                      ),
                      onInfo: controller.hasInfoSheet
                          ? controller.showInfoSheet
                          : null,
                    ),
                    if (loading)
                      const TrendsMetricSwitcherSkeleton()
                    else
                      _MetricSwitcher(controller: controller),
                    if (loading)
                      const TrendsPeriodSkeleton()
                    else
                      _PeriodControl(controller: controller),
                    if (_showsDay(state)) _DayNav(controller: controller),
                    // The metric body grows with text size and with a live
                    // capsule above the tab bar, so it scrolls instead of
                    // overflowing; it is top aligned, so a short body keeps
                    // every pixel where it was.
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: _body(),
                      ),
                    ),
                    TdTabBar(
                      nav: TdNav(
                        active: NavTab.trends,
                        onTap: (tab) =>
                            Get.find<ShellNavController>().open(tab),
                      ),
                      capsule: const LiveGlanceCapsule(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TdModalLayer(
            label: TrendsCopy.metricLabel(controller.metric.value),
            onDismiss: controller.hideInfoSheet,
            child: state == TrendsScreenState.hrvInfoSheet
                ? TrendsMetricInfoSheet(controller: controller)
                : null,
          ),
        ],
      );
    });
  }

  /// Whether the frame shows one day: every Day frame, and a metric without
  /// long ranges, which keeps its day on any period.
  bool _showsDay(TrendsScreenState state) =>
      controller.period.value == TrendPeriod.day ||
      switch (state) {
        TrendsScreenState.avgHrDisabled ||
        TrendsScreenState.efficiencyDisabled ||
        TrendsScreenState.heartRateTrendUnavailable => true,
        _ => false,
      };

  String _status(TrendsScreenState state) => switch (state) {
    TrendsScreenState.loading => TrendsCopy.loadingStatus,
    TrendsScreenState.failed ||
    TrendsScreenState.trendError => TrendsCopy.offlineStatus,
    TrendsScreenState.noDayData ||
    TrendsScreenState.dayNoReading ||
    TrendsScreenState.trendEmpty => TrendsCopy.pageSpan(controller),
    _ when controller.connectivityOffline => TrendsCopy.savedStatus,
    _ => TrendsCopy.pageSpan(controller),
  };

  bool _statusMuted(TrendsScreenState state) => switch (state) {
    TrendsScreenState.loading ||
    TrendsScreenState.failed ||
    TrendsScreenState.trendError => true,
    _ => false,
  };

  /// The selected row's body. The metric, the range and the notes are read here
  /// so the page rebuilds when one changes, and the body remounts on a range
  /// change so its chart starts fresh.
  Widget _body() {
    controller.dayNotes.value;
    final metric = controller.metric.value;
    final period = controller.period.value;
    final state = controller.screenState;
    if (TrendsSharedStateBody.handles(state)) {
      return KeyedSubtree(
        key: ValueKey(state),
        child: TrendsSharedStateBody(controller: controller),
      );
    }
    if (controller.isYearFrame) {
      return KeyedSubtree(
        key: ValueKey((metric, period)),
        child: YearTrendView(controller: controller),
      );
    }
    final body = switch (metric) {
      TrendsMetric.recovery => RecoveryTrendView(controller: controller),
      TrendsMetric.sleep => SleepTrendView(controller: controller),
      TrendsMetric.stress => StressTrendView(controller: controller),
      TrendsMetric.hrv => HrvTrendView(controller: controller),
      TrendsMetric.rhr => RhrTrendView(controller: controller),
      TrendsMetric.heartRate => HeartRateTrendView(controller: controller),
      TrendsMetric.spo2 => Spo2TrendView(controller: controller),
      TrendsMetric.breath => BreathTrendView(controller: controller),
      TrendsMetric.temp => TempTrendView(controller: controller),
      TrendsMetric.load => LoadTrendView(controller: controller),
      TrendsMetric.calories => CaloriesTrendView(controller: controller),
      TrendsMetric.avgHr => AvgHrTrendView(controller: controller),
      TrendsMetric.efficiency => EfficiencyTrendView(controller: controller),
      TrendsMetric.sleepHrs => SleepHrsTrendView(controller: controller),
      TrendsMetric.inBed => InBedTrendView(controller: controller),
    };
    return KeyedSubtree(key: ValueKey((metric, period)), child: body);
  }
}

class _MetricSwitcher extends StatelessWidget {
  const _MetricSwitcher({required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final selected = _metricOrder.indexWhere(
      (entry) => entry.$1 == controller.metric.value,
    );
    final index = selected < 0 ? 0 : selected;
    final start = index <= 1 ? 0 : index - 1;
    final chips = [
      for (var offset = 0; offset < 3; offset++)
        _metricOrder[(start + offset) % _metricOrder.length],
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 31),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Arrow(
            icon: TdIcons.chevronLeft,
            label: TrendsCopy.previousMetric,
            onTap: () => _step(-1),
          ),
          Expanded(
            // Three long names in large text give way together rather than
            // pushing an arrow off the row.
            child: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (metric, label) in chips)
                        Padding(
                          key: ValueKey(label),
                          padding: const EdgeInsets.symmetric(
                            horizontal: TdSize.sp2,
                          ),
                          child: _chip(context, metric, label),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _Arrow(
            icon: TdIcons.chevronRight,
            label: TrendsCopy.nextMetric,
            onTap: () => _step(1),
          ),
        ],
      ),
    );
  }

  void _step(int delta) {
    final selected = _metricOrder.indexWhere(
      (entry) => entry.$1 == controller.metric.value,
    );
    var index = selected < 0 ? 0 : selected;
    for (var attempt = 0; attempt < _metricOrder.length; attempt++) {
      index = (index + delta) % _metricOrder.length;
      final metric = _metricOrder[index].$1;
      if (metric != null) {
        controller.selectMetric(metric);
        return;
      }
    }
  }

  Widget _chip(BuildContext context, TrendsMetric? metric, String label) {
    final td = context.td;
    final selected = metric != null && controller.metric.value == metric;
    return TdTap(
      selected: selected,
      onTap: metric == null
          ? null
          : () {
              if (selected) {
                if (metric == TrendsMetric.hrv) {
                  controller.toggleHrvMeasures();
                }
                return;
              }
              controller.selectMetric(metric);
            },
      child: AnimatedContainer(
        duration: tdMotion(context, _fillTime),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 31),
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp7,
          horizontal: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: selected ? td.navon : td.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          maxLines: 1,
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
  const _Arrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Null draws the arrow dim and without its tile, the look the year pager
  /// gives a button that cannot act now.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      label: label,
      control: true,
      onTap: onTap,
      child: Container(
        width: TdSize.sp28,
        height: TdSize.sp28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null ? null : td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Icon(
          icon,
          size: TdSize.sp14,
          color: onTap == null ? td.dim : td.mut,
        ),
      ),
    );
  }
}

/// The day every Day frame shows, between the arrows that move it.
class _DayNav extends StatelessWidget {
  const _DayNav({required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final today = controller.isToday;
    final stamp = TrendsCopy.dayStamp(controller.dayKey.value);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Arrow(
          icon: TdIcons.chevronLeft,
          label: TrendsCopy.previousDay,
          onTap: controller.previousDay,
        ),
        Flexible(
          child: Text(
            today ? TrendsCopy.today : stamp,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
              letterSpacing: 1,
            ),
          ),
        ),
        _Arrow(
          icon: TdIcons.chevronRight,
          label: TrendsCopy.nextDay,
          onTap: today ? null : controller.nextDay,
        ),
      ],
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

  /// Whether this frame draws every range but Day as off: a day-only metric
  /// with a range tapped. The Day frame keeps the range tiles in their usual
  /// colour.
  bool get _offRanges =>
      controller.period.value != TrendPeriod.day &&
      (controller.metric.value == TrendsMetric.avgHr ||
          controller.metric.value == TrendsMetric.efficiency);

  /// Whether this frame draws every range but Day as locked: a minute-only
  /// metric with a range tapped. Day stays the selected period and keeps its
  /// tap, the range tiles carry a lock and do nothing.
  bool get _lockedRanges =>
      controller.period.value != TrendPeriod.day &&
      controller.metric.value == TrendsMetric.heartRate;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: TdSize.sp40),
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
    final current = controller.period.value;
    final locked = _lockedRanges && period != TrendPeriod.day;
    final selected = locked
        ? false
        : _offRanges
        ? period == TrendPeriod.day
        : current == period;
    return TdTap(
      selected: selected,
      // A day-only metric draws Day as the selected period even when a range
      // was tapped, since the range tiles are off. A minute-only metric draws
      // the ranges locked instead. Day stays tappable so the frame can return
      // to its own body.
      onTap: locked || current == period
          ? null
          : () => controller.selectPeriod(period),
      control: !selected,
      child: AnimatedContainer(
        duration: tdMotion(context, _fillTime),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: TdSize.sp32),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? td.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp2,
            children: [
              if (locked) Icon(TdIcons.lock, size: TdSize.sp12, color: td.dim),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  color: selected ? td.card : (_offRanges ? td.dim : td.mut),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The Y tile. It selects the year frame on every metric the server serves a
  /// year trend for. A metric without one draws the tile off, like a day-only
  /// metric's ranges, and the tile does nothing.
  Widget _yearTile(BuildContext context) {
    final td = context.td;
    final available = controller.metric.value.hasYear;
    final selected = controller.isYearFrame;
    final off = _offRanges || !available;
    return TdTap(
      selected: selected,
      onTap: available && !selected
          ? () => controller.selectPeriod(TrendPeriod.year)
          : null,
      control: !selected,
      child: AnimatedContainer(
        duration: tdMotion(context, _fillTime),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: TdSize.sp32),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? td.ink : (off ? td.bg : td.well),
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          'Y',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBody,
            fontWeight: TdWeight.fwBold,
            color: selected ? td.card : (off ? td.dim : td.ink),
          ),
        ),
      ),
    );
  }
}
