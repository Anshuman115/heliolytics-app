import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/stress/stress_zone_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/monitor/health_monitor_readings.dart';
import 'package:heliolytics/health/monitor/metric_assessment.dart';

class HomeStatusRow extends ConsumerWidget {
  final DayMetric day;
  final VoidCallback? onHealthTap;
  final VoidCallback? onStressTap;
  final List<MetricDef> definitions;

  const HomeStatusRow({
    super.key,
    required this.day,
    this.onHealthTap,
    this.onStressTap,
    required this.definitions,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(metricComparisonProvider(day.dayKey)).valueOrNull ?? const [];
    final assessments = healthMetricAssessments(day, history);
    var inRange = 0;
    var total = 0;
    for (final definition in definitions) {
      if (definition.value(day) == null) continue;
      final assessment = assessments[definition.id] ?? MetricAssessment.noData;
      if (assessment.tier == MetricTier.unknown) continue;
      total++;
      if (assessment.tier == MetricTier.optimal) inRange++;
    }
    final allClear = total > 0 && inRange == total;
    final healthColor = total == 0
        ? HelioColors.textMuted
        : allClear ? HelioColors.optimalGreen : HelioColors.recoveryMid;
    final stress = day.stressAvg;
    final stressLabel = _stressLabel(stress);
    final stressColor = _stressColor(stress);

    return Row(
      children: [
        Expanded(
          child: _card(
            title: 'Health',
            onTap: onHealthTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _statusBadge(
                      total == 0
                          ? Icons.remove
                          : allClear ? Icons.check : Icons.priority_high,
                      healthColor,
                    ),
                    const SizedBox(width: HelioSpacing.md),
                    Text(
                      total == 0
                          ? 'NO DATA'
                          : allClear ? 'ALL CLEAR' : 'CHECK METRICS',
                      style: HelioTypography.capsLabel.copyWith(
                        fontSize: 10,
                        color: healthColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  total > 0 ? '$inRange / $total in range' : 'No assessed vitals yet',
                  style: HelioTypography.bodyMuted.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: HelioSpacing.sm),
        Expanded(
          child: _card(
            title: 'Stress',
            onTap: onStressTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _statusBadge(Icons.show_chart, stressColor),
                    const SizedBox(width: HelioSpacing.md),
                    Text(
                      stressLabel,
                      style: HelioTypography.capsLabel.copyWith(
                        fontSize: 10,
                        color: stressColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  stress != null
                      ? '${stress.toStringAsFixed(1)} daily mean'
                      : 'No data yet',
                  style: HelioTypography.bodyMuted.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _card({
    required String title,
    required Widget child,
    VoidCallback? onTap,
  }) {
    return HelioSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(HelioSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: HelioTypography.capsLabel.copyWith(fontSize: 10),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 14,
                color: HelioColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: HelioSpacing.md),
          child,
        ],
      ),
    );
  }

  Widget _statusBadge(IconData icon, Color color) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Icon(icon, size: 17, color: color),
  );

  Color _stressColor(double? stress) => stress == null
      ? HelioColors.textMuted
      : stressZoneColor(stressZoneOf(stress));

  String _stressLabel(double? stress) =>
      stress == null ? 'NO DATA' : stressZoneLabel(stressZoneOf(stress));

}
