// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/steps_bars_card.dart';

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
        dayKey: controller.dayKey.value,
        period: MetricPeriodControl(
          selected: controller.period.value.index,
          onChanged: (index) =>
              controller.selectPeriod(StepsPeriod.values[index]),
        ),
        content: _content(context, state),
      );
    });
  }

  String _status(StepsPageState state) => switch (state) {
    StepsPageState.loading => HealthMetricsCopy.statusSyncing,
    StepsPageState.failed => HealthMetricsCopy.statusSyncError,
    StepsPageState.offline => HealthMetricsCopy.statusOffline,
    _ => periodStatus(
      controller.period.value.index,
      dayKey: controller.dayKey.value,
      isToday: !controller.canGoNext,
    ),
  };

  bool _muted(StepsPageState state) =>
      state == StepsPageState.loading ||
      state == StepsPageState.failed ||
      state == StepsPageState.offline;

  Widget _content(BuildContext context, StepsPageState state) {
    final showDots = !controller.period.value.fromHistory;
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
          StepsPageState.loading => [
            TdLoading(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  const HealthMetricsHeroSkeleton(),
                  const HealthMetricsChartSkeleton(),
                  if (showDots) const HealthMetricsDotsSkeleton(),
                ],
              ),
            ),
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
            _hero(state),
            if (showDots) _dots(),
          ],
          StepsPageState.noSteps => [
            _hero(state),
            const HealthMetricsDashedBox(
              height: 200,
              title: HealthMetricsCopy.noStepsRecorded,
              subtitle: HealthMetricsCopy.wearStrap,
            ),
            if (showDots) _dots(),
          ],
          StepsPageState.range => [
            _hero(state),
            _rangeCard(),
            if (showDots) _dots(),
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

  Widget _hero(StepsPageState state) =>
      controller.period.value == StepsPeriod.day
      ? _dayHero(state)
      : _rangeHero(state);

  /// The range's first and last day, as W, M and 6M name them; the year names
  /// its months.
  (String, String) get _rangeEnds {
    final from = controller.rangeStart;
    final to = controller.dayKey.value;
    return controller.period.value == StepsPeriod.year
        ? (HealthMetricsCopy.monthYear(from), HealthMetricsCopy.monthYear(to))
        : (HealthMetricsCopy.shortDate(from), HealthMetricsCopy.shortDate(to));
  }

  Widget _rangeHero(StepsPageState state) {
    final selected = controller.period.value;
    final average = controller.rangeAverage;
    final (from, to) = _rangeEnds;
    return HealthMetricsHero(
      caption: HealthMetricsCopy.stepsRangeCaption(switch (selected) {
        StepsPeriod.year => HealthMetricsCopy.lastTwelveMonths,
        StepsPeriod.sixMonths => HealthMetricsCopy.lastSixMonths,
        StepsPeriod.month => HealthMetricsCopy.lastThirtyDays,
        _ => HealthMetricsCopy.lastSevenDays,
      }),
      dayHeader: HealthMetricsCopy.dateSpan(from, to),
      entity: (controller.dayKey.value, selected),
      value: average == null ? null : HealthMetricsCopy.stepsCount(average),
      unit: HealthMetricsCopy.avgPerDay,
      chip: MetricChipSpec(
        label: HealthMetricsCopy.daysCount(
          controller.rangeDaysWithData,
          selected.days,
        ),
        icon: TdIcons.footprints,
        tone: MetricChipTone.well,
      ),
      dashed: state == StepsPageState.noSteps,
    );
  }

  Widget _rangeCard() {
    final (from, to) = _rangeEnds;
    final weekly = controller.period.value.fromHistory;
    return MetricRangeBarsCard(
      caption: weekly ? HealthMetricsCopy.byWeek : HealthMetricsCopy.byDay,
      values: controller.rangeBars,
      startLabel: from,
      endLabel: to,
      footnote: weekly
          ? HealthMetricsCopy.gapsWeeks
          : HealthMetricsCopy.gapsDays,
    );
  }

  Widget _dayHero(StepsPageState state) {
    final total = controller.total;
    final caption = switch (state) {
      StepsPageState.noSteps =>
        controller.canGoNext
            ? HealthMetricsCopy.stepsLabel
            : HealthMetricsCopy.stepsTodayCaption(),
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
      StepsChip.none => null,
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
