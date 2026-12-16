// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Health metrics › Distance: the day's total, the phone route behind it, the
/// step estimate and the last 30 days.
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
        period: const MetricPeriodControl(selected: DistanceCopy.periodDay),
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
                children: [_hero(context, state), _dots()],
              ),
            ),
          ],
          DistancePageState.dayTotal ||
          DistancePageState.fromRoute ||
          DistancePageState.estimated => [
            _hero(context, state),
            DistanceChartCard(
              controller: controller,
              state: state,
              onActivity: _openRouteActivity,
            ),
            _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(BuildContext context, DistancePageState state) {
    final total = controller.totalKm;
    final estimated = state == DistancePageState.estimated;
    final caption = state == DistancePageState.offline
        ? DistanceCopy.savedCaption(
            controller.savedCopyClock ?? HealthMetricsCopy.dash,
          )
        : DistanceCopy.captionFor(controller.isToday, controller.dayLabel);
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      trailing: _dateNav(context),
      value: total == null
          ? null
          : estimated
          ? DistanceCopy.estimatedValue(total)
          : distanceInChosenUnit(total).toStringAsFixed(1),
      unit: distanceUnitLabel(),
      chip: _chip(state),
    );
  }

  /// `‹ MON 30 NOV ›`; the half over each arrow moves the day, and the right
  /// half stops on today.
  Widget _dateNav(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          HealthMetricsCopy.dayHeader(controller.dayLabel),
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            color: context.td.mut,
            letterSpacing: 1,
          ),
        ),
        Positioned.fill(
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.previousDay,
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.nextDay,
                ),
              ),
            ],
          ),
        ),
      ],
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
    DistancePageState.estimated => const MetricChipSpec(
      label: DistanceCopy.chipEstimated,
      icon: TdIcons.footprints,
      tone: MetricChipTone.well,
    ),
    _ => const MetricChipSpec(
      label: DistanceCopy.chipRouteSteps,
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
