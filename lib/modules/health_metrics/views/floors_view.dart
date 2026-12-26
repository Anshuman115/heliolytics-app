// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/metric_span.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/floors_bars_card.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

/// Health metrics › Floors: the day's floors against the goal, the hourly
/// bars, the last recorded minute and the last 30 days.
class FloorsView extends GetView<FloorsController> {
  const FloorsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            TdTopBar(
              kind: TopBarKind.trends,
              title: HealthMetricsCopy.pageTitle,
              status: _status(state),
              statusDotColor: _muted(state) ? context.td.dim : null,
            ),
            MetricSwitcher(
              labels: HealthMetricsCopy.floorsSwitcher,
              dayKey: controller.dayKey.value,
            ),
            MetricPeriodControl(
              selected: controller.span.value.index,
              onChanged: (index) =>
                  controller.span.value = MetricSpan.values[index],
              count: MetricSpan.values.length,
            ),
            ..._content(state),
            const Spacer(),
            TdNav(
              active: NavTab.trends,
              onTap: (tab) => Get.find<ShellNavController>().open(tab),
            ),
          ],
        ),
      );
    });
  }

  String _status(FloorsPageState state) => switch (state) {
    FloorsPageState.loading => HealthMetricsCopy.statusSyncing,
    FloorsPageState.failed => HealthMetricsCopy.statusSyncError,
    _ => periodStatus(
      controller.span.value.index,
      dayKey: controller.dayKey.value,
      isToday: !controller.canGoNext,
    ),
  };

  bool _muted(FloorsPageState state) =>
      state == FloorsPageState.loading || state == FloorsPageState.failed;

  List<Widget> _content(FloorsPageState state) {
    final note = switch (state) {
      FloorsPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      FloorsPageState.flatDay => HealthMetricsCopy.flatDay,
      _ => null,
    };
    return switch (state) {
      FloorsPageState.loading => const [
        TdLoading(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              HealthMetricsHeroSkeleton(),
              HealthMetricsChartSkeleton(),
              HealthMetricsDotsSkeleton(),
            ],
          ),
        ),
      ],
      FloorsPageState.failed => [
        HealthMetricsBanner(
          failed: true,
          title: HealthMetricsCopy.floorsUnavailable,
          subtitle: HealthMetricsCopy.noAnswer,
          onRetry: controller.retry,
        ),
        const HealthMetricsDashedBox(
          height: 180,
          title: HealthMetricsCopy.nothingToShow,
          subtitle: HealthMetricsCopy.tryAgain,
        ),
        HealthMetricsNote(text: note),
      ],
      FloorsPageState.neverCounted ||
      FloorsPageState.flatDay ||
      FloorsPageState.loaded when controller.span.value != MetricSpan.day => [
        MetricSpanSection(
          label: HealthMetricsCopy.floorsLabel,
          endKey: controller.dayKey.value,
          days: controller.span.value.days,
          values: {
            for (final day in controller.totals30)
              if (day.floors != null) day.dayKey: day.floors!.toDouble(),
          },
          format: (value) => HealthMetricsCopy.floorsCount(value.round()),
          unit: HealthMetricsCopy.floorsUnit,
          icon: TdIcons.footprints,
        ),
        _dots(),
        if (note != null) HealthMetricsNote(text: note),
      ],
      FloorsPageState.neverCounted => [
        _hero(state),
        HealthMetricsDashedBox(
          height: 200,
          title: controller.canGoNext
              ? HealthMetricsCopy.noFloors
              : HealthMetricsCopy.noFloorsYet,
        ),
        _dots(),
      ],
      FloorsPageState.flatDay || FloorsPageState.loaded => [
        _hero(state),
        FloorsBarsCard(controller: controller),
        _dots(),
        if (note != null) HealthMetricsNote(text: note),
      ],
    };
  }

  Widget _hero(FloorsPageState state) {
    final total = controller.total;
    final caption = state == FloorsPageState.neverCounted
        ? HealthMetricsCopy.floorsLabel
        : HealthMetricsCopy.floorsCaption(controller.asOfClock);
    final chip = switch (controller.chip) {
      FloorsChip.ahead => const MetricChipSpec(
        label: HealthMetricsCopy.chipAhead,
        icon: TdIcons.trendingUp,
        tone: MetricChipTone.accent,
      ),
      FloorsChip.none => null,
    };
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      trailing: HealthMetricsDateNav(
        label: controller.dayLabel,
        onPrevious: controller.previousDay,
        onNext: controller.nextDay,
        atEnd: !controller.canGoNext,
      ),
      entity: controller.dayKey.value,
      value: total == null ? null : HealthMetricsCopy.floorsCount(total),
      unit: HealthMetricsCopy.floorsUnit,
      chip: chip,
      dashed: state == FloorsPageState.neverCounted,
      measure: false,
    );
  }

  Widget _dots() => MetricDotsCard(
    legend: const [
      (label: HealthMetricsCopy.legendMet, kind: DotKind.good),
      (label: HealthMetricsCopy.legendClose, kind: DotKind.fair),
      (label: HealthMetricsCopy.legendLow, kind: DotKind.low),
    ],
    dots: floorsDayDots(controller.dots),
  );
}

/// The 30 day dot kinds for the strip: a filled dot for a met goal, a ring
/// for close, a pale dot for low, a hollow dot for a day with no reading, and
/// the haloed accent for the selected day.
List<DotKind> floorsDayDots(List<FloorsDayDot> dots) => [
  for (final dot in dots)
    dot.isToday
        ? DotKind.today
        : switch (dot.band) {
            FloorsDayBand.met => DotKind.good,
            FloorsDayBand.close => DotKind.fair,
            FloorsDayBand.low => DotKind.low,
            FloorsDayBand.none => DotKind.empty,
          },
];
