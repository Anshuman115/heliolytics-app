import 'package:flutter/material.dart';

import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/monitor/metric_assessment.dart';
import 'package:heliolytics/health/monitor/metric_baseline.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/stress/stress_zones.dart';

/// Minimum half-width of a typical band, per metric. Without a floor, a very
/// steady metric yields a hair-thin band and every trivial wobble reads as
/// abnormal.
const double healthBandFloorRespRate = 1.0; // br/min
const double healthBandFloorRestingHr = 3.0; // bpm
const double healthBandFloorHrv = 5.0; // ms

/// Skin temperature is shown as deviation from baseline; this is the band
/// either side of it that counts as normal.
const double healthSkinTempBandC = 0.2;

/// Blood oxygen has a genuine clinical range, so it is not baseline-relative.
const double healthSpo2MinPct = 95;
const double healthSpo2MaxPct = 100;

class HealthReading {
  final String label;
  final IconData icon;
  final String? value;
  final String unit;
  final MetricAssessment assessment;

  final String metricId;

  const HealthReading({
    required this.label,
    required this.icon,
    required this.value,
    required this.unit,
    required this.assessment,
    required this.metricId,
  });
}

HealthReading _reading(String id, DayMetric day, MetricAssessment assessment) {
  final definition = MetricCatalog.byId(id)!;
  return HealthReading(
    label: definition.readingTitle,
    icon: definition.readingIcon,
    value: definition.readingValue(day),
    unit: definition.readingUnit,
    assessment: assessment,
    metricId: definition.id,
  );
}

List<DayMetric> _priorDays(List<DayMetric> all, String dayKey) {
  final prior = all.where((d) => d.dayKey.compareTo(dayKey) < 0).toList()
    ..sort((a, b) => b.dayKey.compareTo(a.dayKey));
  return prior;
}

MetricBaseline? _baselineOf(
  List<DayMetric> prior,
  double? Function(DayMetric) select, {
  required double bandFloor,
}) {
  final vals = <double>[];
  for (final d in prior) {
    final v = select(d);
    if (v != null) vals.add(v);
  }
  return computeMetricBaseline(vals, bandFloor: bandFloor);
}

Map<String, MetricAssessment> healthMetricAssessments(
  DayMetric day,
  List<DayMetric> allDays,
) {
  final prior = _priorDays(allDays, day.dayKey);
  final assessments = <String, MetricAssessment>{
    for (final entry in const {
      'resp_rate': healthBandFloorRespRate,
      'rhr': healthBandFloorRestingHr,
      'hrv': healthBandFloorHrv,
    }.entries)
      entry.key: assessAgainstBaseline(
        MetricCatalog.byId(entry.key)!.value(day)?.toDouble(),
        _baselineOf(
          prior,
          (day) => MetricCatalog.byId(entry.key)!.value(day)?.toDouble(),
          bandFloor: entry.value,
        ),
        decimals: 1,
      ),
    'spo2': assessAgainstRange(
      MetricCatalog.byId('spo2')!.value(day)?.toDouble(),
      min: healthSpo2MinPct,
      max: healthSpo2MaxPct,
      unit: '%',
      decimals: 1,
    ),
    'temperature': assessDeviation(
      day.skinTempDeviationC,
      band: healthSkinTempBandC,
      decimals: 2,
    ),
    'stress': day.stressAvg == null
        ? MetricAssessment.noData
        : MetricAssessment(
            tier: stressZoneOf(day.stressAvg!) == StressZone.low
                ? MetricTier.optimal
                : MetricTier.caution,
            label: stressZoneLabel(stressZoneOf(day.stressAvg!)),
          ),
  };
  return assessments;
}

List<HealthReading> _readings(
  List<String> ids,
  DayMetric day,
  List<DayMetric> allDays,
) {
  final assessments = healthMetricAssessments(day, allDays);
  return [
    for (final id in ids)
      if (MetricCatalog.byId(id)!.showReadingWithoutValue ||
          MetricCatalog.byId(id)!.value(day) != null)
        _reading(
          id,
          day,
          assessments[id] ??
              (MetricCatalog.byId(id)!.value(day) == null
                  ? MetricAssessment.noData
                  : MetricAssessment.recorded),
        ),
  ];
}

List<HealthReading> buildHealthReadings({
  required DayMetric day,
  required List<DayMetric> allDays,
}) => _readings(
  const ['resp_rate', 'spo2', 'rhr', 'hrv', 'temperature'],
  day,
  allDays,
);

List<HealthReading> buildHomeHealthReadings({
  required DayBundle bundle,
  required List<DayMetric> allDays,
}) => bundle.day == null ? const [] : _readings(
  const [
    'hrv', 'rhr', 'spo2', 'calories', 'sleep_hours',
    'sleep_efficiency', 'avg_hr', 'time_in_bed',
  ],
  bundle.day!,
  allDays,
);
