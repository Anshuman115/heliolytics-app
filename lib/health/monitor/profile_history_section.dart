import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class ProfileHistorySection extends ConsumerWidget {
  const ProfileHistorySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dayKey = ref.watch(todayDayKeyProvider);
    final range = (
      from: shiftDayKey(dayKey, -(metricTrendMonthDays - 1)),
      to: dayKey,
    );
    return DayAsyncBody(
      dayKey: dayKey,
      value: ref.watch(metricTrendRangeProvider(range)),
      scrollable: false,
      data: _history,
    );
  }

  Widget _history(List<DayMetric> history) {
    if (history.isEmpty) return const SizedBox.shrink();
    final sleep = MetricStats.fromDays(history, (day) => day.sleepScore).max?.toInt();
    final recovery = MetricStats.fromDays(history, (day) => day.readiness).max?.toInt();
    final load = MetricStats.fromDays(history, (day) => day.trainingLoad).max;
    final activeDays = history.where(_hasActivity).length;
    final steps = history.fold<int>(0, (sum, day) => sum + (day.steps ?? 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HelioSurfaceCard(
          color: HelioColors.surface,
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('PERSONAL RECORDS', style: HelioTypography.sectionTitle),
              const SizedBox(height: HelioSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: _Record(
                      label: 'BEST SLEEP',
                      value: sleep == null ? '—' : '$sleep%',
                      color: HelioColors.sleepBlue,
                    ),
                  ),
                  Expanded(
                    child: _Record(
                      label: 'PEAK RECOVERY',
                      value: recovery == null ? '—' : '$recovery%',
                      color: HelioColors.recoveryHigh,
                    ),
                  ),
                  Expanded(
                    child: _Record(
                      label: 'MAX LOAD',
                      value: load == null ? '—' : load.toStringAsFixed(1),
                      color: HelioColors.strainBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: HelioSpacing.lg,
            vertical: HelioSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('ACTIVE DAYS', style: HelioTypography.sectionTitle),
              ),
              Text(
                '$activeDays / ${history.length}',
                style: HelioTypography.body,
              ),
            ],
          ),
        ),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: HelioSpacing.lg,
            vertical: HelioSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '30-DAY STEPS',
                  style: HelioTypography.sectionTitle,
                ),
              ),
              Text(formatStepCount(steps), style: HelioTypography.body),
            ],
          ),
        ),
      ],
    );
  }



  bool _hasActivity(DayMetric day) =>
      (day.steps ?? 0) > 0 || day.workoutCount > 0 || day.autoActivityCount > 0;

}

class _Record extends StatelessWidget {
  const _Record({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: HelioTypography.scoreMedium.copyWith(color: color, fontSize: 24),
      ),
      const SizedBox(height: HelioSpacing.xs),
      Text(label, style: HelioTypography.capsLabel.copyWith(fontSize: 9)),
    ],
  );
}
