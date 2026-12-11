// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/core/widgets/components/td_top_bar.dart';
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
            const MetricSwitcher(labels: RegularityCopy.switcher),
            const MetricPeriodControl(selected: 1, dayLocked: true),
            _content(state),
            const Spacer(),
            const TdNav(active: NavTab.trends),
          ],
        ),
      );
    });
  }

  String _status(RegularityPageState state) => switch (state) {
    RegularityPageState.loading => HealthMetricsCopy.statusSyncing,
    RegularityPageState.failed => HealthMetricsCopy.statusSyncError,
    RegularityPageState.offline => HealthMetricsCopy.statusOffline,
    RegularityPageState.notEnoughNights => HealthMetricsCopy.statusLearning,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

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
          RegularityPageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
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
            // The saved copy is drawn lighter, as Pen shows a cached day.
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots(state)),
          ],
          RegularityPageState.notEnoughNights => [
            _hero(state),
            RegularityChartCard(controller: controller, learning: true),
            _dots(state),
          ],
          RegularityPageState.scored || RegularityPageState.irregular => [
            _hero(state),
            RegularityChartCard(controller: controller),
            _dots(state),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(RegularityPageState state) {
    final caption = state == RegularityPageState.offline
        ? RegularityCopy.savedCaption(
            controller.savedCopyClock ?? HealthMetricsCopy.dash,
          )
        : RegularityCopy.indexCaption;
    final index = controller.index;
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      value: index?.toString(),
      unit: RegularityCopy.unit,
      chip: _chip(state),
      dashed: index == null,
    );
  }

  MetricChipSpec? _chip(RegularityPageState state) => switch (state) {
    RegularityPageState.notEnoughNights => MetricChipSpec(
      label: RegularityCopy.nightsCount(
        controller.nightsUsed,
        controller.minNights,
      ),
      icon: TdIcons.moon,
      tone: MetricChipTone.well,
    ),
    _ => switch (controller.band) {
      RegularityBand.regular => const MetricChipSpec(
        label: RegularityCopy.chipRegular,
        icon: TdIcons.repeat,
        tone: MetricChipTone.accent,
      ),
      RegularityBand.fair => const MetricChipSpec(
        label: RegularityCopy.chipFair,
        icon: TdIcons.repeat,
        tone: MetricChipTone.accent,
      ),
      RegularityBand.irregular => const MetricChipSpec(
        label: RegularityCopy.chipIrregular,
        icon: TdIcons.shuffle,
        tone: MetricChipTone.accent,
      ),
      null => null,
    },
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
