// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_parts.dart';

/// Health metrics › Regularity: the Sleep Regularity Index, the seven nights
/// behind it and the 30-night score strip.
class RegularityView extends GetView<RegularityController> {
  const RegularityView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return HealthMetricsShell(
        status: _status(state),
        statusMuted: _muted(state),
        switcher: RegularityCopy.switcher,
        onSwitch: _openNeighbor,
        period: MetricPeriodControl(
          selected: controller.period.value.index,
          dayLocked: true,
          onChanged: (index) =>
              controller.selectPeriod(RegularityPeriod.values[index]),
        ),
        content: _content(state),
      );
    });
  }

  void _openNeighbor(int index) {
    if (index == HealthMetricsCopy.switcherPrevious) {
      controller.openSleep();
    } else if (index == HealthMetricsCopy.switcherNext) {
      controller.openStress();
    }
  }

  String _status(RegularityPageState state) => switch (state) {
    RegularityPageState.loading => HealthMetricsCopy.statusSyncing,
    RegularityPageState.failed => HealthMetricsCopy.statusSyncError,
    RegularityPageState.offline => HealthMetricsCopy.statusOffline,
    RegularityPageState.notEnoughNights => HealthMetricsCopy.statusLearning,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  /// The 30-night strip belongs to the W and M pages; 6M and Y span longer
  /// than it does.
  bool get _showsDots => !controller.period.value.fromTrend;

  bool _muted(RegularityPageState state) =>
      state == RegularityPageState.loading ||
      state == RegularityPageState.failed ||
      state == RegularityPageState.offline;

  Widget _content(RegularityPageState state) {
    final note = switch (state) {
      RegularityPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      RegularityPageState.offline =>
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
          RegularityPageState.loading => [
            const HealthMetricsHeroSkeleton(),
            const HealthMetricsChartSkeleton(),
            if (_showsDots) const HealthMetricsDotsSkeleton(),
          ],
          RegularityPageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: RegularityCopy.unavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: HealthMetricsCopy.nothingToShow,
              subtitle: HealthMetricsCopy.tryAgain,
            ),
          ],
          RegularityPageState.offline => [
            HealthMetricsBanner(
              failed: false,
              title: HealthMetricsCopy.offlineTitle,
              subtitle: HealthMetricsCopy.showingSync(
                controller.savedCopyClock ?? HealthMetricsCopy.dash,
              ),
              onRetry: controller.retry,
            ),
            // The saved copy is drawn lighter, as OpenPencil shows a cached day.
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
            if (_showsDots)
              Opacity(
                opacity: HealthMetricsCopy.cachedFade,
                child: _dots(state),
              ),
          ],
          RegularityPageState.notEnoughNights => [
            _hero(state),
            RegularityChartCard(controller: controller, learning: true),
            _dots(state),
          ],
          RegularityPageState.scored => [
            _hero(state),
            RegularityChartCard(controller: controller),
            _dots(state),
          ],
          RegularityPageState.rangeScored => [
            _hero(state),
            _rangeCard(),
            if (_showsDots) _dots(state),
          ],
          RegularityPageState.rangeEmpty => [
            _hero(state),
            const HealthMetricsDashedBox(
              height: 200,
              title: RegularityCopy.noScores,
              subtitle: RegularityCopy.needsWear,
            ),
            if (_showsDots) _dots(state),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  /// The range's first and last day, as M and 6M name them; the year names its
  /// months.
  (String, String) get _rangeEnds {
    final from = controller.rangeStart;
    final to = controller.rangeEnd;
    if (from == null || to == null) {
      return (HealthMetricsCopy.dash, HealthMetricsCopy.dash);
    }
    return controller.period.value == RegularityPeriod.year
        ? (HealthMetricsCopy.monthYear(from), HealthMetricsCopy.monthYear(to))
        : (HealthMetricsCopy.shortDate(from), HealthMetricsCopy.shortDate(to));
  }

  Widget _rangeCard() {
    final (from, to) = _rangeEnds;
    final nights = controller.period.value == RegularityPeriod.month;
    return MetricRangeBarsCard(
      caption: nights ? RegularityCopy.byNight : RegularityCopy.byWeek,
      values: controller.rangeValues,
      startLabel: from,
      endLabel: to,
      footnote: nights ? RegularityCopy.gapsNights : RegularityCopy.gapsWeeks,
    );
  }

  Widget _rangeHero() {
    final selected = controller.period.value;
    final average = controller.rangeAverage;
    final (from, to) = _rangeEnds;
    final withData = controller.rangeWithData;
    return HealthMetricsHero(
      caption: switch (selected) {
        RegularityPeriod.year => RegularityCopy.yearCaption,
        RegularityPeriod.sixMonths => RegularityCopy.sixMonthsCaption,
        _ => RegularityCopy.monthCaption,
      },
      dayHeader: controller.rangeStart == null
          ? ''
          : HealthMetricsCopy.dateSpan(from, to),
      value: average?.toString(),
      unit: RegularityCopy.unit,
      chip: MetricChipSpec(
        label: selected.fromTrend
            ? RegularityCopy.weeksCount(withData, controller.rangeValues.length)
            : RegularityCopy.nightsCount(
                withData,
                RegularityController.monthNights,
              ),
        icon: TdIcons.moon,
        tone: MetricChipTone.well,
      ),
      dashed: average == null,
    );
  }

  Widget _hero(RegularityPageState state) {
    final selected = controller.period.value;
    if (selected != RegularityPeriod.week) return _rangeHero();
    final caption = state == RegularityPageState.offline
        ? RegularityCopy.savedCaption(
            controller.savedCopyClock ?? HealthMetricsCopy.dash,
          )
        : RegularityCopy.indexCaption;
    final index = controller.index;
    final dashed =
        index == null && state == RegularityPageState.notEnoughNights;
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      value: index?.toString() ?? (dashed ? null : HealthMetricsCopy.dash),
      unit: RegularityCopy.unit,
      chip: _chip(state),
      dashed: dashed,
    );
  }

  /// The learning chip on a short day; a scored day shows no band word,
  /// because the server sends no hero band yet.
  MetricChipSpec? _chip(RegularityPageState state) => switch (state) {
    RegularityPageState.notEnoughNights => MetricChipSpec(
      label: RegularityCopy.nightsCount(
        controller.nightsUsed,
        controller.minNights,
      ),
      icon: TdIcons.moon,
      tone: MetricChipTone.well,
    ),
    _ => null,
  };

  Widget _dots(RegularityPageState state) {
    final bands = controller.dots;
    final learning = state == RegularityPageState.notEnoughNights;
    return MetricDotsCard(
      caption: RegularityCopy.dotsCaption,
      legend: const [
        (label: RegularityCopy.bandRegular, kind: DotKind.good),
        (label: RegularityCopy.bandFair, kind: DotKind.fair),
        (label: RegularityCopy.bandIrregular, kind: DotKind.low),
      ],
      dots: [
        for (var index = 0; index < bands.length; index++)
          if (index == bands.length - 1)
            learning ? DotKind.pending : DotKind.today
          else
            _kind(bands[index]),
      ],
    );
  }

  DotKind _kind(RegularityBand? band) => switch (band) {
    RegularityBand.regular => DotKind.good,
    RegularityBand.fair => DotKind.fair,
    RegularityBand.irregular => DotKind.low,
    null => DotKind.empty,
  };
}
