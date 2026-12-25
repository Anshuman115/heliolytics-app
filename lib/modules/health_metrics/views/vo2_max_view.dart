// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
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
import 'package:heliolytics/modules/health_metrics/views/withheld_card.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Health metrics › VO2 max: the headline and where it comes from, the band
/// scale, the profile estimate, the strap workouts and the last 30 days.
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
              statusMuted: state != Vo2MaxPageState.ready,
              switcher: Vo2MaxCopy.switcher,
              dayKey: controller.dayKey.value,
              content: _content(context, state),
            ),
            if (sheetOpen) Vo2MaxSourcesSheet(controller: controller),
          ],
        ),
      );
    });
  }

  /// Opens the form that fixes [reason] and reads the page again once it
  /// closes.
  Future<void> _openForm(Vo2MaxWithheldReason reason) async {
    await Get.toNamed<void>(switch (reason) {
      Vo2MaxWithheldReason.needsActivity => Routes.profileExtras,
      Vo2MaxWithheldReason.confirmActivity => Routes.confirmActivity,
      _ => Routes.profileEdit,
    });
    await controller.load();
  }

  String _status(Vo2MaxPageState state) => switch (state) {
    Vo2MaxPageState.loading => HealthMetricsCopy.statusSyncing,
    Vo2MaxPageState.failed => HealthMetricsCopy.statusSyncError,
    Vo2MaxPageState.offline => HealthMetricsCopy.statusOffline,
    Vo2MaxPageState.ready => HealthMetricsCopy.statusThirtyDays,
  };

  Widget _content(BuildContext context, Vo2MaxPageState state) {
    final note = switch (state) {
      Vo2MaxPageState.failed => Vo2MaxCopy.cloudIsQuiet,
      Vo2MaxPageState.offline =>
        controller.savedCopyClock == null
            ? Vo2MaxCopy.cloudIsQuiet
            : HealthMetricsCopy.lastSeen(controller.savedCopyClock!),
      _ => controller.note,
    };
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
            Opacity(
              opacity: HealthMetricsCopy.cachedFade,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  _hero(),
                  ?_sourceLine(context),
                  if (controller.hasTrend) _dots(),
                ],
              ),
            ),
          ],
          Vo2MaxPageState.ready => [
            _hero(),
            ?_sourceLine(context),
            if (controller.bands.isNotEmpty)
              Vo2MaxScaleCard(controller: controller),
            ?_withheld(),
            ?_profile(),
            if (controller.hasTrend || controller.sources.isNotEmpty)
              Vo2MaxChartCard(
                controller: controller,
                onSources: controller.openSourceSheet,
              ),
            if (controller.hasTrend) _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero() {
    final day = controller.day;
    final source = day?.source;
    final value = switch (source) {
      null => null,
      Vo2MaxOrigin.profile =>
        day?.low == null || day?.high == null
            ? null
            : Vo2MaxCopy.range(day!.low!, day.high!),
      _ => day?.value?.round().toString(),
    };
    final band = day?.band?.label;
    return HealthMetricsHero(
      caption: Vo2MaxCopy.caption(source),
      dayHeader: '',
      value: value,
      unit: Vo2MaxCopy.unit,
      chip: value == null
          ? MetricChipSpec(
              label:
                  day?.profile?.withheld?.reason ==
                      Vo2MaxWithheldReason.preparing
                  ? Vo2MaxCopy.preparingChip
                  : Vo2MaxCopy.noEstimateChip,
              icon: TdIcons.activity,
              tone: MetricChipTone.well,
            )
          : band == null
          ? null
          : MetricChipSpec(
              label: band,
              icon: TdIcons.award,
              tone: MetricChipTone.accent,
            ),
      dashed: value == null,
    );
  }

  /// Where the headline comes from and when, or null without a headline.
  Widget? _sourceLine(BuildContext context) {
    final day = controller.day;
    final valueDay = day?.valueDay;
    final source = day?.source;
    if (source == null || valueDay == null) return null;
    return Text(
      switch (source) {
        Vo2MaxOrigin.strapWorkout => Vo2MaxCopy.fromWorkout(
          controller.headlineWorkout?.sportName,
          valueDay,
        ),
        Vo2MaxOrigin.strapLastValid => Vo2MaxCopy.lastValid(valueDay),
        Vo2MaxOrigin.profile => Vo2MaxCopy.fromProfile(valueDay),
      },
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsBody,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
      ),
    );
  }

  Widget? _withheld() {
    final withheld = controller.day?.profile?.withheld;
    if (withheld == null) return null;
    final action = Vo2MaxCopy.action(withheld.reason);
    return WithheldCard(
      caption: Vo2MaxCopy.profileCaption,
      message: Vo2MaxCopy.withheld(withheld),
      actionLabel: action,
      onAction: withheld.reason == Vo2MaxWithheldReason.preparing
          ? controller.retry
          : () => _openForm(withheld.reason),
    );
  }

  Widget? _profile() {
    final day = controller.day;
    final profile = day?.profile;
    if (profile?.value == null) return null;
    return Vo2MaxProfileCard(
      profile: profile!,
      showRange: day?.source != Vo2MaxOrigin.profile,
    );
  }

  Widget _dots() {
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
    return MetricDotsCard(
      caption: Vo2MaxCopy.dotsCaption,
      legend: const [
        (label: Vo2MaxCopy.legendNew, kind: DotKind.good),
        (label: Vo2MaxCopy.legendCarried, kind: DotKind.fair),
      ],
      dots: kinds,
    );
  }
}
