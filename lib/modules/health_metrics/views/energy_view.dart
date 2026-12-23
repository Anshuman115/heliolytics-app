// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/energy.dart';
import 'package:heliolytics/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/energy_breakdown_sheet.dart';
import 'package:heliolytics/modules/health_metrics/views/energy_curve_card.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

/// Health metrics › Energy: the battery now, the day's curve and the 30-day
/// mornings, with the breakdown sheet over the loaded page.
class EnergyView extends GetView<EnergyController> {
  const EnergyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdSheetScope(
        open: state == EnergyPageState.breakdown,
        onClose: controller.closeBreakdown,
        child: Stack(
          fit: StackFit.expand,
          children: [
            HealthMetricsShell(
              status: _status(state),
              statusMuted: _muted(state),
              switcher: HealthMetricsCopy.energySwitcher,
              dayKey: controller.dayKey.value,
              content: _content(context, state),
            ),
            if (state == EnergyPageState.breakdown)
              EnergyBreakdownSheet(controller: controller),
          ],
        ),
      );
    });
  }

  String _status(EnergyPageState state) => switch (state) {
    EnergyPageState.loading => HealthMetricsCopy.statusSyncing,
    EnergyPageState.failed => HealthMetricsCopy.statusSyncError,
    EnergyPageState.offline => HealthMetricsCopy.statusOffline,
    EnergyPageState.firstNight => HealthMetricsCopy.statusLearning,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(EnergyPageState state) =>
      state == EnergyPageState.loading ||
      state == EnergyPageState.failed ||
      state == EnergyPageState.offline;

  Widget _content(BuildContext context, EnergyPageState state) {
    final note = switch (state) {
      EnergyPageState.firstNight => HealthMetricsCopy.learningYou,
      EnergyPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      EnergyPageState.offline =>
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
          EnergyPageState.loading => _loading(),
          EnergyPageState.failed => [
            _banner(failed: true),
            const HealthMetricsDashedBox(
              height: 180,
              title: HealthMetricsCopy.nothingToShow,
              subtitle: HealthMetricsCopy.tryAgain,
            ),
          ],
          EnergyPageState.offline => [
            _banner(failed: false),
            // The cached drawer is drawn lighter, as OpenPencil shows a saved copy.
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots(state)),
          ],
          EnergyPageState.firstNight => [
            _hero(state),
            const HealthMetricsDashedBox(
              height: 200,
              title: HealthMetricsCopy.afterFirstNight,
              subtitle: HealthMetricsCopy.sleepFillsIt,
            ),
            _dots(state),
          ],
          EnergyPageState.dayCurve ||
          EnergyPageState.low ||
          EnergyPageState.breakdown => [
            _hero(state),
            _curve(state),
            _dots(state),
          ],
        },
        if (note != null && state != EnergyPageState.breakdown)
          HealthMetricsNote(text: note),
      ],
    );
  }

  List<Widget> _loading() => const [
    HealthMetricsHeroSkeleton(),
    HealthMetricsChartSkeleton(),
    HealthMetricsDotsSkeleton(),
  ];

  Widget _banner({required bool failed}) => Padding(
    padding: const EdgeInsets.only(bottom: 0),
    child: HealthMetricsBanner(
      failed: failed,
      title: failed
          ? HealthMetricsCopy.energyUnavailable
          : HealthMetricsCopy.offlineTitle,
      subtitle: failed
          ? HealthMetricsCopy.noAnswer
          : HealthMetricsCopy.showingSync(
              controller.savedCopyClock ?? HealthMetricsCopy.dash,
            ),
      onRetry: controller.retry,
    ),
  );

  Widget _hero(EnergyPageState state) {
    final caption = switch (state) {
      EnergyPageState.firstNight => HealthMetricsCopy.energyCaption(null),
      EnergyPageState.offline => HealthMetricsCopy.energySavedCaption(
        controller.savedCopyClock,
      ),
      _ when controller.canGoNext => HealthMetricsCopy.energySavedCaption(
        controller.curveEndsAtClock,
      ),
      _ => HealthMetricsCopy.energyCaption(controller.curveEndsAtClock),
    };
    final chip = switch (controller.chip) {
      null => null,
      EnergyChip.good => const MetricChipSpec(
        label: HealthMetricsCopy.chipGood,
        icon: TdIcons.batteryFull,
        tone: MetricChipTone.accent,
      ),
      EnergyChip.runningLow => const MetricChipSpec(
        label: HealthMetricsCopy.chipRunningLow,
        icon: TdIcons.batteryLow,
        tone: MetricChipTone.accent,
      ),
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
      value: controller.now?.toString(),
      unit: HealthMetricsCopy.ofHundred,
      chip: state == EnergyPageState.firstNight
          ? const MetricChipSpec(
              label: HealthMetricsCopy.chipLearning,
              icon: TdIcons.sparkles,
              tone: MetricChipTone.well,
            )
          : chip,
      dashed: state == EnergyPageState.firstNight,
    );
  }

  Widget _curve(EnergyPageState state) => EnergyCurveCard(
    series: controller.series,
    asleep: controller.asleepBand,
    recharged: controller.recharged,
    drained: controller.drained,
    waking: controller.waking,
    onTap: state == EnergyPageState.breakdown ? null : controller.openBreakdown,
  );

  Widget _dots(EnergyPageState state) {
    final values = state == EnergyPageState.firstNight
        ? const <EnergyWakingDay>[]
        : controller.waking30;
    return MetricDotsCard(
      legend: const [
        (label: HealthMetricsCopy.legendFull, kind: DotKind.good),
        (label: HealthMetricsCopy.legendSome, kind: DotKind.fair),
        (label: HealthMetricsCopy.legendLow, kind: DotKind.low),
      ],
      dots: energyWakingDots(values),
    );
  }
}

/// The 30 day dot kinds for a set of morning values: a filled dot for a full
/// morning, a ring for some, a pale dot for low, a hollow dot for a day with
/// no reading, and the haloed accent for the last day, which the page shows.
List<DotKind> energyWakingDots(List<EnergyWakingDay> values) {
  final dots = <DotKind>[
    for (final value in values)
      switch (value.classification) {
        EnergyWakingBand.full => DotKind.good,
        EnergyWakingBand.some => DotKind.fair,
        EnergyWakingBand.low => DotKind.low,
        null => DotKind.empty,
      },
  ];
  if (dots.isNotEmpty) dots[dots.length - 1] = DotKind.today;
  while (dots.length < 30) {
    dots.insert(0, DotKind.empty);
  }
  return dots;
}
