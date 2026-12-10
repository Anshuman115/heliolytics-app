import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/health/heart_rate/continuous_hr_metric_section.dart';
import 'package:heliolytics/health/metric/metric_series_section.dart';
import 'package:heliolytics/health/recovery/recovery_metric_section.dart';
import 'package:heliolytics/health/metric/scalar_metric_section.dart';
import 'package:heliolytics/health/sleep/sleep_metric_body.dart';
import 'package:heliolytics/health/activity/strain_metric_section.dart';
import 'package:heliolytics/health/metric/temperature_metric_section.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';

class MetricDetailBody extends StatelessWidget {
  final MetricDef definition;
  final DayBundle bundle;
  final DetailMetrics detail;
  final String dayKey;

  const MetricDetailBody({
    super.key,
    required this.definition,
    required this.bundle,
    required this.detail,
    required this.dayKey,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _readings(),
        if (definition.showDescription) ...[
          const SizedBox(height: HelioSpacing.lg),
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.lg),
            child: Text(definition.detail, style: HelioTypography.bodyMuted),
          ),
        ],
      ],
    );
  }

  Widget _readings() {
    if (definition.body == MetricBody.sleep) {
      return SleepMetricBody(
        bundle: bundle,
        dayKey: dayKey,
        stressSamples: detail.seriesFor(dayKey, HealthSeries.stress),
      );
    }
    final day = bundle.day;
    if (definition.body == MetricBody.recovery) {
      if (day == null) return const _NoDayData();
      return RecoveryMetricSection(day: day);
    }
    if (definition.body == MetricBody.heartRate) {
      return ContinuousHrMetricSection(
        definition: definition,
        day: day,
        samples: detail.heartRateFor(dayKey),
      );
    }
    if (definition.body == MetricBody.temperature) {
      return TemperatureMetricSection(
        definition: definition,
        samples: detail.tempFor(dayKey),
      );
    }
    if (definition.body == MetricBody.strain) {
      if (day == null) return const _NoDayData();
      return StrainMetricSection(
        day: day,
        heartRate: detail.heartRateFor(dayKey),
      );
    }
    if (definition.seriesKey case final key?) {
      return MetricSeriesSection(
        definition: definition,
        day: day,
        samples: detail.seriesFor(dayKey, key),
      );
    }
    return ScalarMetricSection(definition: definition, bundle: bundle);
  }
}

class _NoDayData extends StatelessWidget {
  const _NoDayData();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: HelioSpacing.xl),
    child: Text(
      'No metrics were stored for this day.',
      style: HelioTypography.bodyMuted,
    ),
  );
}
