// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/heart_points_sources_sheet.dart';
import 'package:heliolytics/modules/health_metrics/views/heart_points_week_card.dart';

/// Health metrics › Heart points: the rolling seven day total against the
/// weekly aim, the seven day bars, the sources sheet and the last 30 days.
class HeartPointsView extends GetView<HeartPointsController> {
  const HeartPointsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdSheetScope(
        open: state == HeartPointsPageState.detail,
        onClose: controller.closeSources,
        child: Stack(
          fit: StackFit.expand,
          children: [
            HealthMetricsShell(
              status: _status(state),
              statusMuted: _muted(state),
              switcher: HealthMetricsCopy.heartPointsSwitcher,
              dayKey: controller.dayKey.value,
              content: _content(state),
            ),
            if (state == HeartPointsPageState.detail)
              HeartPointsSourcesSheet(controller: controller),
          ],
        ),
      );
    });
  }

  String _status(HeartPointsPageState state) => switch (state) {
    HeartPointsPageState.loading => HealthMetricsCopy.statusSyncing,
    HeartPointsPageState.failed => HealthMetricsCopy.statusSyncError,
    HeartPointsPageState.offline => HealthMetricsCopy.statusOffline,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(HeartPointsPageState state) =>
      state == HeartPointsPageState.loading ||
      state == HeartPointsPageState.failed ||
      state == HeartPointsPageState.offline;

  Widget _content(HeartPointsPageState state) {
    final note = switch (state) {
      HeartPointsPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      HeartPointsPageState.offline =>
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
          HeartPointsPageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
          ],
          HeartPointsPageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: HealthMetricsCopy.pointsUnavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: HealthMetricsCopy.nothingToShow,
              subtitle: HealthMetricsCopy.tryAgain,
            ),
          ],
          HeartPointsPageState.offline => [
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
          HeartPointsPageState.noneYet => [
            _hero(state),
            const HealthMetricsDashedBox(
              height: 200,
              title: HealthMetricsCopy.noPointsInSevenDays,
              subtitle: HealthMetricsCopy.raiseHeartRate,
            ),
            _dots(),
          ],
          HeartPointsPageState.detail || HeartPointsPageState.sevenDayTotal => [
            _hero(state),
            HeartPointsWeekCard(
              controller: controller,
              onTap: state == HeartPointsPageState.detail
                  ? null
                  : controller.openSources,
            ),
            _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(HeartPointsPageState state) {
    final caption = switch (state) {
      HeartPointsPageState.offline => HealthMetricsCopy.savedCaption(
        HealthMetricsCopy.heartPointsLabel,
        controller.savedCopyClock,
      ),
      _ => HealthMetricsCopy.weekCaption(HealthMetricsCopy.heartPointsLabel),
    };
    final chip = switch (state) {
      HeartPointsPageState.noneYet => MetricChipSpec(
        label: HealthMetricsCopy.aimChip(controller.aim),
        icon: TdIcons.target,
        tone: MetricChipTone.well,
      ),
      _ => switch (controller.gapToAim) {
        null => null,
        final gap => MetricChipSpec(
          label: HealthMetricsCopy.toGo(gap),
          icon: TdIcons.target,
          tone: MetricChipTone.accent,
        ),
      },
    };
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      value: controller.total7?.toString(),
      unit: HealthMetricsCopy.pts,
      chip: chip,
      dashed: state == HeartPointsPageState.noneYet,
    );
  }

  Widget _dots() => MetricDotsCard(
    legend: const [
      (label: HealthMetricsCopy.legendMet, kind: DotKind.good),
      (label: HealthMetricsCopy.legendClose, kind: DotKind.fair),
      (label: HealthMetricsCopy.legendLow, kind: DotKind.low),
    ],
    dots: healthMetricDots(controller.dots30),
  );
}
