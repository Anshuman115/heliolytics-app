// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/active_minutes_day_card.dart';
import 'package:heliolytics/app/modules/health_metrics/views/active_minutes_week_card.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';

/// Health metrics › Active minutes: the rolling seven day weighted total
/// against the 150 minute aim, one day's hours, and the last 30 days.
class ActiveMinutesView extends GetView<ActiveMinutesController> {
  const ActiveMinutesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return HealthMetricsShell(
        status: _status(state),
        statusMuted: _muted(state),
        switcher: HealthMetricsCopy.activeMinutesSwitcher,
        period: MetricPeriodControl(
          selected: controller.period.value == ActiveMinutesPeriod.day
              ? HealthMetricsCopy.periodDay
              : HealthMetricsCopy.periodWeek,
          onChanged: _selectPeriod,
        ),
        content: _content(context, state),
      );
    });
  }

  String _status(ActiveMinutesPageState state) => switch (state) {
    ActiveMinutesPageState.loading => HealthMetricsCopy.statusSyncing,
    ActiveMinutesPageState.failed => HealthMetricsCopy.statusSyncError,
    ActiveMinutesPageState.offline => HealthMetricsCopy.statusOffline,
    _ => HealthMetricsCopy.statusThirtyDays,
  };

  bool _muted(ActiveMinutesPageState state) =>
      state == ActiveMinutesPageState.loading ||
      state == ActiveMinutesPageState.failed ||
      state == ActiveMinutesPageState.offline;

  void _selectPeriod(int index) {
    switch (index) {
      case HealthMetricsCopy.periodDay:
        controller.selectPeriod(ActiveMinutesPeriod.day);
      case HealthMetricsCopy.periodWeek:
        controller.selectPeriod(ActiveMinutesPeriod.week);
    }
  }

  Widget _content(BuildContext context, ActiveMinutesPageState state) {
    final note = switch (state) {
      ActiveMinutesPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      ActiveMinutesPageState.offline =>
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
          ActiveMinutesPageState.loading => const [
            HealthMetricsHeroSkeleton(),
            HealthMetricsChartSkeleton(),
            HealthMetricsDotsSkeleton(),
          ],
          ActiveMinutesPageState.failed => [
            HealthMetricsBanner(
              failed: true,
              title: HealthMetricsCopy.minutesUnavailable,
              subtitle: HealthMetricsCopy.noAnswer,
              onRetry: controller.retry,
            ),
            const HealthMetricsDashedBox(
              height: 180,
              title: HealthMetricsCopy.nothingToShow,
              subtitle: HealthMetricsCopy.tryAgain,
            ),
          ],
          ActiveMinutesPageState.offline => [
            HealthMetricsBanner(
              failed: false,
              title: HealthMetricsCopy.offlineTitle,
              subtitle: HealthMetricsCopy.showingSync(
                controller.savedCopyClock ?? HealthMetricsCopy.dash,
              ),
              onRetry: controller.retry,
            ),
            // The cached drawer is drawn lighter, as OpenPencil shows a saved copy.
            Opacity(
              opacity: HealthMetricsCopy.cachedFade,
              child: _hero(context, state),
            ),
            Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots()),
          ],
          ActiveMinutesPageState.dayDetail => [
            _hero(context, state),
            ActiveMinutesDayCard(controller: controller),
            _dots(),
          ],
          ActiveMinutesPageState.aimMet || ActiveMinutesPageState.weekVs150 => [
            _hero(context, state),
            ActiveMinutesWeekCard(controller: controller),
            _dots(),
          ],
        },
        HealthMetricsNote(text: note),
      ],
    );
  }

  Widget _hero(BuildContext context, ActiveMinutesPageState state) {
    final dayDetail = state == ActiveMinutesPageState.dayDetail;
    final caption = switch (state) {
      ActiveMinutesPageState.offline => HealthMetricsCopy.savedCaption(
        HealthMetricsCopy.activeMinutesLabel,
        controller.savedCopyClock,
      ),
      ActiveMinutesPageState.dayDetail => HealthMetricsCopy.todayCaption(
        HealthMetricsCopy.activeMinutesLabel,
      ),
      _ => HealthMetricsCopy.weekCaption(HealthMetricsCopy.activeMinutesLabel),
    };
    final chip = switch (state) {
      ActiveMinutesPageState.dayDetail => MetricChipSpec(
        label: HealthMetricsCopy.hardChip(controller.vigorous ?? 0),
        icon: TdIcons.flame,
        tone: MetricChipTone.accent,
      ),
      _ =>
        controller.aimMet
            ? const MetricChipSpec(
                label: HealthMetricsCopy.chipAimMet,
                icon: TdIcons.check,
                tone: MetricChipTone.accent,
              )
            : switch (controller.gapToAim) {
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
      trailing: dayDetail ? _dateNav(context) : null,
      value: dayDetail
          ? controller.weightedDay?.toString()
          : controller.total7?.toString(),
      unit: HealthMetricsCopy.min,
      chip: chip,
    );
  }

  /// `‹ MON 30 NOV ›`; the half over each arrow moves the day.
  Widget _dateNav(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          '${HealthMetricsCopy.dayOpen}${controller.dayLabel}'
          '${HealthMetricsCopy.dayClose}',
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

  Widget _dots() => MetricDotsCard(
    legend: const [
      (label: HealthMetricsCopy.legendMet, kind: DotKind.good),
      (label: HealthMetricsCopy.legendClose, kind: DotKind.fair),
      (label: HealthMetricsCopy.legendLow, kind: DotKind.low),
    ],
    dots: healthMetricDots(controller.dots30),
  );
}
