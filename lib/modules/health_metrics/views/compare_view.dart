// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/compare_series.dart';
import 'package:heliolytics/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_copy.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';

/// Health metrics › Compare: two metrics over a period, the days they moved
/// together and the sheet that picks either metric.
class CompareView extends GetView<CompareController> {
  const CompareView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final td = context.td;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      return TdSheetScope(
        open: controller.pickerOpen.value,
        onClose: controller.closePicker,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              TdScreen(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp10,
                  children: [
                    TdBackBar(
                      title: CompareCopy.title,
                      padding: EdgeInsets.zero,
                      actions: [
                        TdIconButton(
                          icon: TdIcons.arrowLeftRight,
                          label: CompareCopy.swap,
                          onPressed: controller.swap,
                        ),
                      ],
                    ),
                    MetricPeriodControl(
                      selected: controller.range.value.index,
                      dayLocked: true,
                      onChanged: _changeRange,
                    ),
                    if (_showsPickers(state))
                      ComparePickers(
                        first: CompareCopy.metricName(controller.metricA.value),
                        second: CompareCopy.metricName(
                          controller.metricB.value,
                        ),
                        onTap: controller.openPicker,
                      ),
                    ..._content(state, td.dl),
                    const Spacer(),
                    TdNav(
                      active: NavTab.trends,
                      onTap: (tab) => Get.find<ShellNavController>().open(tab),
                    ),
                  ],
                ),
              ),
              if (controller.pickerOpen.value)
                ComparePickerSheet(
                  controller: controller,
                  side: controller.pickerSide.value,
                ),
            ],
          ),
        ),
      );
    });
  }

  /// The picker pills draw only over a chart; the loading, failed and saved
  /// copy frames start at the first card.
  bool _showsPickers(ComparePageState state) => switch (state) {
    ComparePageState.overlaid || ComparePageState.noOverlap => true,
    ComparePageState.loading ||
    ComparePageState.failed ||
    ComparePageState.offline => false,
  };

  /// The Day tile is locked, as OpenPencil draws it; the other tiles read their
  /// period again.
  void _changeRange(int index) {
    if (index == HealthMetricsCopy.periodDay) return;
    controller.setRange(CompareRange.values[index]);
  }

  List<Widget> _content(ComparePageState state, Color skeleton) {
    switch (state) {
      case ComparePageState.loading:
        return [
          HealthMetricsHeroSkeleton(color: skeleton),
          HealthMetricsChartSkeleton(color: skeleton),
          HealthMetricsDotsSkeleton(color: skeleton),
        ];
      case ComparePageState.failed:
        return [
          HealthMetricsBanner(
            failed: true,
            title: CompareCopy.unavailable,
            subtitle: HealthMetricsCopy.noAnswer,
            onRetry: controller.retry,
          ),
          const HealthMetricsDashedBox(
            height: 180,
            title: HealthMetricsCopy.nothingToShow,
            subtitle: HealthMetricsCopy.tryAgain,
          ),
          HealthMetricsNote(
            text: controller.phoneOffline
                ? TimeToRecoverCopy.checkConnection
                : HealthMetricsCopy.cloudIsQuiet,
          ),
        ];
      case ComparePageState.offline:
        final clock = controller.savedCopyClock;
        return [
          HealthMetricsBanner(
            failed: false,
            title: HealthMetricsCopy.offlineTitle,
            subtitle: clock == null
                ? HealthMetricsCopy.cloudIsQuiet
                : HealthMetricsCopy.showingSync(clock),
            onRetry: controller.retry,
          ),
          Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
          Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots(state)),
          HealthMetricsNote(
            text: clock == null
                ? HealthMetricsCopy.cloudIsQuiet
                : HealthMetricsCopy.lastSeen(clock),
          ),
        ];
      case ComparePageState.noOverlap:
        return [
          _hero(state),
          HealthMetricsDashedBox(
            height: 170,
            title: CompareCopy.noDaysWithBoth,
            subtitle: CompareCopy.tryLongerRange,
            action: TdPill(
              label: CompareCopy.showSixMonths,
              tone: PillTone.ink,
              size: PillSize.compact,
              onTap: () => controller.setRange(CompareRange.sixMonths),
            ),
          ),
          _dots(state),
          HealthMetricsNote(
            text: CompareCopy.noOverlapNote(
              controller.metricA.value,
              controller.metricB.value,
            ),
          ),
        ];
      case ComparePageState.overlaid:
        return [
          _hero(state),
          CompareChartCard(
            days: controller.days,
            axis: controller.axisDays,
            firstLegend: CompareCopy.legendName(controller.metricA.value),
            secondLegend: CompareCopy.legendName(controller.metricB.value),
          ),
          _dots(state),
          HealthMetricsNote(
            text: CompareCopy.togetherNote(controller.movedTogetherShare),
          ),
        ];
    }
  }

  /// The count, its shared days and the link. A pair with no count and a pair
  /// with no shared day both draw OpenPencil's dashed number.
  Widget _hero(ComparePageState state) {
    if (state == ComparePageState.noOverlap) {
      return const HealthMetricsHero(
        caption: CompareCopy.heroCaption,
        dayHeader: '',
        dashed: true,
        chip: MetricChipSpec(
          label: CompareCopy.noOverlap,
          icon: TdIcons.unlink,
          tone: MetricChipTone.well,
        ),
      );
    }
    final count = controller.movedTogetherDays;
    final link = CompareCopy.linkLabel(controller.link);
    return HealthMetricsHero(
      caption: state == ComparePageState.offline
          ? CompareCopy.savedHeroCaption(controller.savedCopyClock)
          : CompareCopy.heroCaption,
      dayHeader: '',
      value: count?.toString(),
      unit: CompareCopy.heroUnit(controller.sharedDays),
      dashed: count == null,
      chip: link == null
          ? null
          : MetricChipSpec(
              label: link,
              icon: TdIcons.link,
              tone: controller.link == CompareLink.strong
                  ? MetricChipTone.accent
                  : MetricChipTone.well,
            ),
    );
  }

  /// The period's dots: a filled day for two metrics that moved together, a
  /// ring for a mixed day, a pale day for two that moved apart, and the haloed
  /// accent on today. A pair with no shared day draws every day as one metric
  /// only.
  Widget _dots(ComparePageState state) {
    final states = controller.dotStates;
    final noOverlap = state == ComparePageState.noOverlap;
    return MetricDotsCard(
      caption: CompareCopy.historyCaption(controller.range.value.days),
      legend: noOverlap
          ? const [
              (label: CompareCopy.legendBoth, kind: DotKind.good),
              (label: CompareCopy.legendOneOnly, kind: DotKind.fair),
            ]
          : const [
              (label: CompareCopy.legendTogether, kind: DotKind.good),
              (label: CompareCopy.legendMixed, kind: DotKind.fair),
              (label: CompareCopy.legendApart, kind: DotKind.low),
            ],
      dots: [
        for (final (index, day) in states.indexed)
          if (!noOverlap && index == states.length - 1)
            DotKind.today
          else
            switch (day) {
              CompareDayState.together => DotKind.good,
              CompareDayState.mixed => DotKind.fair,
              CompareDayState.apart => DotKind.low,
              null => DotKind.empty,
            },
      ],
    );
  }
}
