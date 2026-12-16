// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/steps_bars_card.dart';

/// Health metrics › Steps: the day's count against the goal and the usual
/// count by now, the hourly bars and the 30-day totals.
class StepsView extends GetView<StepsController> {
  const StepsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return HealthMetricsShell(
        status: _status(state),
        statusMuted: _muted(state),
        switcher: HealthMetricsCopy.stepsSwitcher,
        content: _content(context, state),
      );
    });
  }

  String _status(StepsPageState state) => switch (state) {
    StepsPageState.loading => HealthMetricsCopy.statusSyncing,
    StepsPageState.failed => HealthMetricsCopy.statusSyncError,
    StepsPageState.offline => HealthMetricsCopy.statusOffline,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(StepsPageState state) =>
      state == StepsPageState.loading ||
      state == StepsPageState.failed ||
      state == StepsPageState.offline;

  Widget _content(BuildContext context, StepsPageState state) {
    final note = switch (state) {
      StepsPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      StepsPageState.offline =>
        controller.savedCopyClock == null
            ? HealthMetricsCopy.cloudIsQuiet
            : HealthMetricsCopy.lastSeen(controller.savedCopyClock!),
      _ => controller.note,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        ...switch (state) {
          StepsPageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
          ],
          StepsPageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: HealthMetricsCopy.stepsUnavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: HealthMetricsCopy.nothingToShow,
              subtitle: HealthMetricsCopy.tryAgain,
            ),
          ],
          StepsPageState.offline => [
            HealthMetricsBanner(
              failed: false,
              title: HealthMetricsCopy.offlineTitle,
              subtitle: HealthMetricsCopy.showingSync(
                controller.savedCopyClock ?? HealthMetricsCopy.dash,
              ),
              onRetry: controller.retry,
            ),
            // The cached drawer is drawn lighter, as OpenPencil shows a saved copy.
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots()),
          ],
          StepsPageState.noSteps => [
            _hero(state),
            const HealthMetricsDashedBox(
              height: 200,
              title: HealthMetricsCopy.noStepsRecorded,
              subtitle: HealthMetricsCopy.wearStrap,
            ),
            _dots(),
          ],
          StepsPageState.hourlyBars ||
          StepsPageState.goalMet ||
          StepsPageState.behindUsual => [
            _hero(state),
            StepsBarsCard(controller: controller),
            _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(StepsPageState state) {
    final total = controller.total;
    final caption = switch (state) {
      StepsPageState.noSteps => HealthMetricsCopy.stepsTodayCaption(),
      StepsPageState.offline => HealthMetricsCopy.stepsSavedCaption(
        controller.savedCopyClock,
      ),
      _ => HealthMetricsCopy.stepsCaption(controller.asOfClock),
    };
    final chip = switch (controller.chip) {
      StepsChip.goalMet => const MetricChipSpec(
        label: HealthMetricsCopy.chipGoalMet,
        icon: TdIcons.check,
        tone: MetricChipTone.accent,
      ),
      StepsChip.ahead => const MetricChipSpec(
        label: HealthMetricsCopy.chipAhead,
        icon: TdIcons.trendingUp,
        tone: MetricChipTone.accent,
      ),
      StepsChip.behindUsual => const MetricChipSpec(
        label: HealthMetricsCopy.chipBehindUsual,
        icon: TdIcons.trendingDown,
        tone: MetricChipTone.well,
      ),
    };
    return HealthMetricsHero(
      caption: caption,
      dayHeader: HealthMetricsCopy.dayHeader(controller.dayLabel),
      value: total == null ? null : HealthMetricsCopy.stepsCount(total),
      chip: state == StepsPageState.noSteps
          ? const MetricChipSpec(
              label: HealthMetricsCopy.chipNoSteps,
              icon: TdIcons.footprints,
              tone: MetricChipTone.well,
            )
          : chip,
      dashed: state == StepsPageState.noSteps,
    );
  }

  Widget _dots() => MetricDotsCard(
    legend: const [
      (label: HealthMetricsCopy.legendMet, kind: DotKind.good),
      (label: HealthMetricsCopy.legendClose, kind: DotKind.fair),
      (label: HealthMetricsCopy.legendLow, kind: DotKind.low),
    ],
    dots: stepsDayDots(controller.totals30),
  );
}

/// The 30 day dot kinds for a set of daily totals: a filled dot for a met
/// goal, a ring for close, a pale dot for low, a hollow dot for a day with no
/// reading, and the haloed accent for the last day, which the page shows.
List<DotKind> stepsDayDots(List<StepsDayTotal> values) {
  final dots = <DotKind>[
    for (final value in values)
      switch (value.classification) {
        StepsDayBand.met => DotKind.good,
        StepsDayBand.close => DotKind.fair,
        StepsDayBand.low => DotKind.low,
        null => DotKind.empty,
      },
  ];
  if (dots.isNotEmpty) dots[dots.length - 1] = DotKind.today;
  while (dots.length < 30) {
    dots.insert(0, DotKind.empty);
  }
  return dots;
}
