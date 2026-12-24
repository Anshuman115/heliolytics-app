// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/metric_span.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Health metrics › Distance: the day's total, the phone route and strap
/// behind it, and the last 30 days.
class DistanceView extends GetView<DistanceController> {
  const DistanceView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return HealthMetricsShell(
        status: _status(state),
        statusMuted: _muted(state),
        switcher: DistanceCopy.switcher,
        dayKey: controller.dayKey.value,
        period: MetricPeriodControl(
          selected: controller.span.value.index,
          onChanged: (index) =>
              controller.span.value = MetricSpan.values[index],
          count: MetricSpan.values.length,
        ),
        content: _content(context, state),
      );
    });
  }

  String _status(DistancePageState state) => switch (state) {
    DistancePageState.loading => HealthMetricsCopy.statusSyncing,
    DistancePageState.failed => HealthMetricsCopy.statusSyncError,
    DistancePageState.offline => HealthMetricsCopy.statusOffline,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(DistancePageState state) =>
      state == DistancePageState.loading ||
      state == DistancePageState.failed ||
      state == DistancePageState.offline;

  Widget _content(BuildContext context, DistancePageState state) {
    final note = switch (state) {
      DistancePageState.failed => DistanceCopy.cloudIsQuiet,
      DistancePageState.offline =>
        controller.savedCopyClock == null
            ? DistanceCopy.cloudIsQuiet
            : HealthMetricsCopy.lastSeen(controller.savedCopyClock!),
      _ => controller.note,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        ...switch (state) {
          DistancePageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
          ],
          DistancePageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: DistanceCopy.unavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: DistanceCopy.nothingToShow,
              subtitle: DistanceCopy.tryAgain,
            ),
          ],
          DistancePageState.offline => [
            HealthMetricsBanner(
              failed: false,
              title: HealthMetricsCopy.offlineTitle,
              subtitle: HealthMetricsCopy.showingSync(
                controller.savedCopyClock ?? HealthMetricsCopy.dash,
              ),
              onRetry: controller.retry,
            ),
            Opacity(
              opacity: HealthMetricsCopy.cachedFade,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  if (_ranged) _span() else _hero(context, state),
                  _dots(),
                ],
              ),
            ),
          ],
          DistancePageState.dayTotal ||
          DistancePageState.fromRoute ||
          DistancePageState.strapOnly => [
            if (_ranged)
              _span()
            else ...[
              _hero(context, state),
              DistanceChartCard(
                controller: controller,
                state: state,
                onActivity: _openRouteActivity,
              ),
            ],
            _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  bool get _ranged => controller.span.value != MetricSpan.day;

  Widget _span() => MetricSpanSection(
    label: DistanceCopy.label,
    endKey: controller.dayKey.value,
    days: controller.span.value.days,
    values: {
      for (final day in controller.totals30)
        if (day.m != null) day.dayKey: distanceInChosenUnit(day.m! / 1000),
    },
    format: (value) => value.toStringAsFixed(1),
    unit: distanceUnitLabel(),
    icon: TdIcons.route,
  );

  Widget _hero(BuildContext context, DistancePageState state) {
    final total = controller.totalKm;
    final caption = state == DistancePageState.offline
        ? DistanceCopy.savedCaption(
            controller.savedCopyClock ?? HealthMetricsCopy.dash,
          )
        : DistanceCopy.captionFor(controller.isToday, controller.dayLabel);
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      trailing: HealthMetricsDateNav(
        label: controller.dayLabel,
        onPrevious: controller.previousDay,
        onNext: controller.nextDay,
        atEnd: controller.isToday,
      ),
      value: total == null
          ? null
          : distanceInChosenUnit(total).toStringAsFixed(1),
      unit: distanceUnitLabel(),
      chip: _chip(state),
    );
  }

  /// The workout behind the route hour, when the activities read found it.
  VoidCallback? get _openRouteActivity {
    final activity = controller.routeActivity;
    if (activity == null) return null;
    return () => Get.toNamed<void>(
      Routes.activityDay(controller.dayKey.value),
      arguments: activity,
    );
  }

  MetricChipSpec _chip(DistancePageState state) => switch (state) {
    DistancePageState.strapOnly => const MetricChipSpec(
      label: DistanceCopy.chipStrapOnly,
      icon: TdIcons.footprints,
      tone: MetricChipTone.well,
    ),
    _ => const MetricChipSpec(
      label: DistanceCopy.chipRouteStrap,
      icon: TdIcons.route,
      tone: MetricChipTone.accent,
    ),
  };

  Widget _dots() {
    final kinds = <DotKind>[
      for (final day in controller.totals30)
        switch (day.classification) {
          DistanceDayBand.long => DotKind.good,
          DistanceDayBand.usual => DotKind.fair,
          DistanceDayBand.short => DotKind.low,
          null => DotKind.empty,
        },
    ];
    while (kinds.length < 30) {
      kinds.insert(0, DotKind.empty);
    }
    if (kinds.isNotEmpty) kinds[kinds.length - 1] = DotKind.today;
    return MetricDotsCard(
      caption: DistanceCopy.dotsCaption,
      legend: const [
        (label: DistanceCopy.legendLong, kind: DotKind.good),
        (label: DistanceCopy.legendUsual, kind: DotKind.fair),
        (label: DistanceCopy.legendShort, kind: DotKind.low),
      ],
      dots: kinds,
    );
  }
}
