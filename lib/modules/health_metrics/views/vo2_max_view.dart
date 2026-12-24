// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Health metrics › VO2 max: the carried estimate, the band scale, the runs
/// behind it and the last 30 days.
class Vo2MaxView extends GetView<Vo2MaxController> {
  const Vo2MaxView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final sheetOpen =
          controller.sourceSheetOpen.value && controller.sources.isNotEmpty;
      return TdSheetScope(
        open: sheetOpen,
        onClose: controller.closeSourceSheet,
        child: Stack(
          fit: StackFit.expand,
          children: [
            HealthMetricsShell(
              status: _status(state),
              statusMuted: _muted(state),
              switcher: Vo2MaxCopy.switcher,
              dayKey: controller.dayKey.value,
              content: _content(state),
            ),
            if (sheetOpen) Vo2MaxSourcesSheet(controller: controller),
          ],
        ),
      );
    });
  }

  /// Reads the page again once the profile page closes.
  Future<void> _openProfile() async {
    await Get.toNamed<void>(Routes.profileEdit);
    await controller.load();
  }

  String _status(Vo2MaxPageState state) => switch (state) {
    Vo2MaxPageState.loading => HealthMetricsCopy.statusSyncing,
    Vo2MaxPageState.failed => HealthMetricsCopy.statusSyncError,
    Vo2MaxPageState.offline => HealthMetricsCopy.statusOffline,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(Vo2MaxPageState state) =>
      state == Vo2MaxPageState.loading ||
      state == Vo2MaxPageState.failed ||
      state == Vo2MaxPageState.offline;

  Widget _content(Vo2MaxPageState state) {
    final note = switch (state) {
      Vo2MaxPageState.failed => Vo2MaxCopy.cloudIsQuiet,
      Vo2MaxPageState.offline =>
        controller.savedCopyClock == null
            ? Vo2MaxCopy.cloudIsQuiet
            : HealthMetricsCopy.lastSeen(controller.savedCopyClock!),
      _ => controller.note,
    };
    final cached = Opacity(
      opacity: HealthMetricsCopy.cachedFade,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [_hero(state), _dots(state)],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        ...switch (state) {
          Vo2MaxPageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
          ],
          Vo2MaxPageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: Vo2MaxCopy.unavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: Vo2MaxCopy.nothingToShow,
              subtitle: Vo2MaxCopy.tryAgain,
            ),
          ],
          Vo2MaxPageState.offline => [
            HealthMetricsBanner(
              failed: false,
              title: HealthMetricsCopy.offlineTitle,
              subtitle: HealthMetricsCopy.showingSync(
                controller.savedCopyClock ?? HealthMetricsCopy.dash,
              ),
              onRetry: controller.retry,
            ),
            cached,
          ],
          Vo2MaxPageState.needsProfile => [
            _hero(state),
            for (final field in controller.missingProfileFields)
              Vo2MaxProfileBanner(field: field, onOpenProfile: _openProfile),
            Vo2MaxChartCard(
              controller: controller,
              onSources: controller.openSourceSheet,
            ),
            _dots(state),
          ],
          Vo2MaxPageState.noEstimate => [
            _hero(state),
            Vo2MaxScaleCard(controller: controller),
            const HealthMetricsDashedBox(
              height: 130,
              title: Vo2MaxCopy.afterARun,
              subtitle: Vo2MaxCopy.carryPhoneForPace,
            ),
            _dots(state),
          ],
          Vo2MaxPageState.value => [
            _hero(state),
            Vo2MaxScaleCard(controller: controller),
            Vo2MaxChartCard(
              controller: controller,
              onSources: controller.openSourceSheet,
            ),
            _dots(state),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(Vo2MaxPageState state) {
    final value = controller.value;
    return HealthMetricsHero(
      caption: Vo2MaxCopy.caption,
      dayHeader: '',
      value: value?.round().toString(),
      unit: Vo2MaxCopy.unit,
      chip: _chip(state),
      dashed: state == Vo2MaxPageState.noEstimate,
    );
  }

  MetricChipSpec? _chip(Vo2MaxPageState state) => switch (state) {
    Vo2MaxPageState.needsProfile => const MetricChipSpec(
      label: Vo2MaxCopy.addAge,
      icon: TdIcons.user,
      tone: MetricChipTone.well,
    ),
    Vo2MaxPageState.noEstimate => const MetricChipSpec(
      label: Vo2MaxCopy.noEstimateChip,
      icon: TdIcons.activity,
      tone: MetricChipTone.well,
    ),
    _ =>
      controller.band != null && controller.fitnessAgeYears != null
          ? MetricChipSpec(
              label: Vo2MaxCopy.goodFor(controller.fitnessAgeYears!),
              icon: TdIcons.award,
              tone: MetricChipTone.accent,
            )
          : null,
  };

  Widget _dots(Vo2MaxPageState state) {
    return MetricDotsCard(
      caption: Vo2MaxCopy.dotsCaption,
      legend: const [
        (label: Vo2MaxCopy.legendNew, kind: DotKind.good),
        (label: Vo2MaxCopy.legendCarried, kind: DotKind.fair),
      ],
      dots: _dotKinds(state),
    );
  }

  List<DotKind> _dotKinds(Vo2MaxPageState state) {
    if (state == Vo2MaxPageState.noEstimate) {
      return [
        for (var index = 0; index < 29; index++) DotKind.empty,
        DotKind.pending,
      ];
    }
    final kinds = <DotKind>[
      for (final day in controller.totals30)
        switch (day.classification) {
          Vo2MaxDayWeight.newEstimate => DotKind.good,
          Vo2MaxDayWeight.carried => DotKind.fair,
          null => DotKind.empty,
        },
    ];
    while (kinds.length < 30) {
      kinds.insert(0, DotKind.empty);
    }
    kinds[kinds.length - 1] = DotKind.today;
    return kinds;
  }
}
