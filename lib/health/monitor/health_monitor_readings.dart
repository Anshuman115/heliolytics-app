import 'package:flutter/material.dart';

import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/monitor/metric_assessment.dart';
import 'package:heliolytics/health/monitor/metric_baseline.dart';
import 'package:heliolytics/health/data/metric_catalog.dart';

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

/// One row of the health monitor, ready to render.
class HealthReading {
  final String label;
  final IconData icon;
  final String? value;
  final String unit;
  final MetricAssessment assessment;

  /// Metric id for the drill-down route, or null if the card is not tappable.
  final String? metricId;

  const HealthReading({
    required this.label,
    required this.icon,
    required this.value,
    required this.unit,
    required this.assessment,
    this.metricId,
  });
}

HealthReading _reading(
  String id,
  DayMetric day,
  MetricAssessment assessment, {
  String? label,
  IconData? icon,
  String? Function(DayMetric)? displayValue,
  String? unit,
}) {
  final definition = MetricCatalog.byId(id)!;
  return HealthReading(
    label: label ?? definition.readingTitle,
    icon: icon ?? definition.readingIcon,
    value: displayValue != null
        ? displayValue(day)
        : (definition.value(day) == null ? null : definition.summaryValue(day)),
    unit: unit ?? definition.readingUnit,
    assessment: assessment,
    metricId: definition.id,
  );
}

/// Prior days only, most recent first.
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

String _signed(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}';

MetricAssessment _availability(Object? value) =>
    value == null ? MetricAssessment.noData : MetricAssessment.recorded;

/// Builds every health-monitor reading for [day], judged against the user's own
/// history in [allDays].
List<HealthReading> buildHealthReadings({
  required DayMetric day,
  required List<DayMetric> allDays,
}) {
  final prior = _priorDays(allDays, day.dayKey);

  final respBase = _baselineOf(
    prior,
    (d) => d.respRate,
    bandFloor: healthBandFloorRespRate,
  );
  final rhrBase = _baselineOf(
    prior,
    (d) => d.restingHr,
    bandFloor: healthBandFloorRestingHr,
  );
  final hrvBase = _baselineOf(
    prior,
    (d) => d.hrvRmssd,
    bandFloor: healthBandFloorHrv,
  );

  return [
    _reading('resp_rate', day,
      assessAgainstBaseline(day.respRate, respBase, decimals: 1)),
    if (day.hasMeasuredSpo2)
      _reading('spo2', day, assessAgainstRange(
        day.spo2Avg,
        min: healthSpo2MinPct,
        max: healthSpo2MaxPct,
        unit: '%',
        decimals: 1,
      )),
    _reading('rhr', day,
      assessAgainstBaseline(day.restingHr, rhrBase, decimals: 1)),
    _reading('hrv', day,
      assessAgainstBaseline(day.hrvRmssd, hrvBase, decimals: 1)),
    _reading('temperature', day, assessDeviation(
      day.skinTempDeviationC,
      band: healthSkinTempBandC,
      decimals: 2,
    ), displayValue: (day) => day.skinTempDeviationC == null ? null : _signed(day.skinTempDeviationC!)),
  ];
}

/// Builds the home-screen reading grid from the selected day's bundle only.
List<HealthReading> buildHomeHealthReadings({
  required DayBundle bundle,
  required List<DayMetric> allDays,
}) {
  final day = bundle.day;
  if (day == null) return const [];
  final prior = _priorDays(allDays, day.dayKey);
  final rhrBase = _baselineOf(
    prior,
    (d) => d.restingHr,
    bandFloor: healthBandFloorRestingHr,
  );
  final hrvBase = _baselineOf(
    prior,
    (d) => d.hrvRmssd,
    bandFloor: healthBandFloorHrv,
  );

  return [
    _reading('hrv', day,
      assessAgainstBaseline(day.hrvRmssd, hrvBase, decimals: 1)),
    _reading('rhr', day,
      assessAgainstBaseline(day.restingHr, rhrBase, decimals: 1)),
    if (day.hasMeasuredSpo2)
      _reading('spo2', day, assessAgainstRange(
        day.spo2Avg,
        min: healthSpo2MinPct,
        max: healthSpo2MaxPct,
        unit: '%',
        decimals: 1,
      )),
    _reading('calories', day, _availability(day.workoutCalories)),
    _reading('sleep', day, _availability(day.sleepMins),
      label: 'HOURS OF SLEEP', icon: Icons.bedtime_outlined,
      displayValue: (day) => day.sleepMins == null ? null : (day.sleepMins! / 60).toStringAsFixed(1),
      unit: 'h'),
    _reading('sleep_efficiency', day, _availability(day.sleepEfficiencyPct)),
    _reading('avg_hr', day, _availability(day.avgHr)),
    _reading('sleep', day, _availability(day.timeInBedMins),
      label: 'TIME IN BED', icon: Icons.king_bed_outlined,
      displayValue: (day) => day.timeInBedMins == null ? null : (day.timeInBedMins! / 60).toStringAsFixed(1),
      unit: 'h'),
  ];
}
