import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_metric_colors.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/temp_sample.dart';
import 'package:heliolytics/health/heart_rate/hr_sample.dart';
import 'package:heliolytics/health/metric/metric_progress.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

/// UI catalog for home cards and drill-down routes.
class MetricCatalog {

  static MetricDef? byId(String id) => _all[id];

  static final _all = <String, MetricDef>{
    'readiness': MetricDef(
      id: 'readiness',
      value: (day) => day.readiness,
      body: MetricBody.recovery,
      showDescription: false,
      progressKind: MetricKind.readiness,
      summarySuffix: '%',
      colorForDay: (day) => recoveryColorForBand(day.readinessBand),
      title: 'Recovery',
      seriesKey: null,
      color: HelioMetricColors.readiness,
      icon: Icons.bolt,
      unit: '',
      note:
          'Daily recovery score from overnight HRV, resting HR, sleep, and breathing rate vs your personal baseline.',
      detail:
          'HRV is the biggest driver, then resting HR, sleep, and breathing rate — each compared to your own ~7–60 day baseline. Compare to yourself, not others. Use it to decide how hard to push today.',
    ),
    'sleep': MetricDef(
      id: 'sleep',
      value: (day) => day.sleepScore,
      body: MetricBody.sleep,
      progressKind: MetricKind.sleep,
      title: 'Sleep',
      seriesKey: null,
      color: HelioMetricColors.sleep,
      icon: Icons.bedtime,
      unit: '',
      note: 'Overnight sleep score and stage breakdown (deep, REM, light).',
      detail:
          'Score reflects duration and architecture. Deep and REM support recovery; light sleep is transitional.',
    ),
    'stress': MetricDef(
      id: 'stress',
      value: (day) => day.stressAvg,
      summaryDecimals: 1,
      title: 'Stress',
      seriesKey: HealthSeries.stress,
      color: HelioMetricColors.stress,
      icon: Icons.psychology,
      unit: '',
      note: 'Auto stress score each minute (0–100). Lower is calmer.',
      detail:
          'Derived from HR variability patterns during the day. Spikes often align with meetings, workouts, or poor sleep.',
    ),
    'hrv': MetricDef(
      id: 'hrv',
      value: (day) => day.hrvRmssd,
      summaryDecimals: 1,
      trendTitle: 'Heart rate variability',
      readingIcon: Icons.monitor_heart_outlined,
      trendFirst: true,
      title: 'HRV',
      seriesKey: HealthSeries.hrv,
      color: HelioMetricColors.hrv,
      icon: Icons.favorite,
      unit: 'ms',
      note:
          'RMSSD heart-rate variability. Higher usually means better recovery.',
      detail:
          'Measured during sleep and rest. Track your personal baseline — compare to yourself, not others.',
    ),
    'rhr': MetricDef(
      id: 'rhr',
      value: (day) => day.restingHr,
      summaryDecimals: 1,
      trendTitle: 'Resting heart rate',
      readingTitle: 'RHR',
      readingIcon: Icons.favorite_outline,
      trendFirst: true,
      title: 'Resting HR',
      seriesKey: null,
      color: HelioMetricColors.restingHr,
      icon: Icons.monitor_heart,
      unit: 'bpm',
      note: 'Lowest five-minute mean heart rate during main sleep.',
      detail:
          'Compared with your own nights, a sustained rise can accompany '
          'illness, poor sleep, or accumulated fatigue. '
          'It is not a diagnosis.',
    ),
    'continuous_hr': MetricDef(
      id: 'continuous_hr',
      value: (day) => day.avgHr,
      summaryDecimals: 1,
      body: MetricBody.heartRate,
      supportsTrend: false,
      title: 'Heart rate',
      seriesKey: null,
      color: HelioMetricColors.restingHr,
      icon: Icons.favorite,
      unit: 'bpm',
      note: 'Minute heart rate from strap type 0x01.',
      detail:
          'The backend stores one heart-rate value per measured minute. '
          'Gaps mean the strap measured nothing in those minutes.',
    ),
    'spo2': MetricDef(
      id: 'spo2',
      value: (day) => day.hasMeasuredSpo2 ? day.spo2Avg : null,
      summaryDecimals: 1,
      trendTitle: 'Blood oxygen',
      readingTitle: 'BLOOD OXYGEN (SPO₂)',
      readingIcon: Icons.water_drop_outlined,
      trendFirst: true,
      title: 'SpO₂',
      seriesKey: HealthSeries.spo2,
      color: HelioMetricColors.spo2,
      icon: Icons.air,
      unit: '%',
      note: 'Blood oxygen spot checks during the day.',
      detail:
          'Typical healthy range is 95–100%. Sustained dips warrant medical follow-up.',
    ),
    'resp_rate': MetricDef(
      id: 'resp_rate',
      value: (day) => day.respRate,
      summaryDecimals: 1,
      readingUnit: 'rpm',
      trendFirst: true,
      title: 'Respiratory rate',
      seriesKey: HealthSeries.resp,
      color: HelioMetricColors.spo2,
      icon: Icons.air,
      unit: 'br/min',
      note: 'Breaths per minute during sleep.',
      detail:
          'Stable baseline is personal. Sudden sustained increases can reflect illness or altitude.',
    ),
    'temperature': MetricDef(
      id: 'temperature',
      value: (day) => day.skinTempNightC,
      summaryDecimals: 2,
      readingTitle: 'SKIN TEMP (FROM BASELINE)',
      readingIcon: Icons.thermostat_outlined,
      body: MetricBody.temperature,
      trendFirst: true,
      title: 'Skin temperature',
      seriesKey: null,
      color: HelioMetricColors.temperature,
      icon: Icons.thermostat,
      unit: '°C',
      note: 'Wrist skin temperature minute samples.',
      detail:
          'Relative changes vs your baseline matter more than absolute values. Useful for illness and cycle tracking.',
    ),
    'pai': MetricDef(
      id: 'pai',
      value: (day) => day.paiScore,
      progressKind: MetricKind.pai,
      title: 'PAI',
      seriesKey: null,
      color: HelioMetricColors.pai,
      icon: Icons.local_fire_department,
      unit: '',
      note: 'Personal Activity Intelligence score from the strap.',
      detail:
          'PAI is the device score for cardiovascular activity. '
          'It is separate from the Banister TRIMP training load.',
    ),
    'load': MetricDef(
      id: 'load',
      value: (day) => day.trainingLoad,
      summaryDecimals: 1,
      body: MetricBody.strain,
      showDescription: false,
      progressKind: MetricKind.load,
      title: 'Training load',
      seriesKey: null,
      color: HelioMetricColors.pai,
      icon: Icons.fitness_center,
      unit: '',
      note: 'Banister TRIMP from measured minute heart rate.',
      detail:
          'TRIMP weights each minute by heart-rate reserve relative to your '
          'estimated maximum and resting heart rate. '
          'Missing birth date or sex leaves load unavailable.',
    ),
    'steps': MetricDef(
      id: 'steps',
      value: (day) => day.steps,
      scalarLabel: 'DAY TOTAL',
      groupDigits: true,
      title: 'Steps',
      seriesKey: null,
      color: HelioMetricColors.pai,
      icon: Icons.directions_walk,
      unit: '',
      note: 'Total steps counted for the calendar day (IST).',
      detail:
          'Includes walking and general movement from the strap accelerometer pipeline.',
    ),
    'calories': MetricDef(
      id: 'calories',
      value: (day) => day.workoutCalories,
      scalarLabel: 'DAY TOTAL',
      readingIcon: Icons.local_fire_department_outlined,
      trendFirst: true,
      title: 'Workout calories',
      seriesKey: null,
      color: HelioMetricColors.pai,
      icon: Icons.local_fire_department,
      unit: 'kcal',
      note: 'Calories recorded by strap workouts for the day.',
      detail:
          'Only recorded workouts report calories. '
          'This is not total daily energy expenditure.',
    ),
    'avg_hr': MetricDef(
      id: 'avg_hr',
      value: (day) => day.avgHr,
      summaryDecimals: 1,
      scalarLabel: 'DAILY AVERAGE',
      readingTitle: 'AVG HEART RATE',
      readingIcon: Icons.favorite_border,
      supportsTrend: false,
      title: 'Average Heart Rate',
      seriesKey: null,
      color: HelioMetricColors.restingHr,
      icon: Icons.favorite,
      unit: 'bpm',
      note: 'Average heart rate for the day.',
      detail:
          'Daily average across synced heart-rate samples. Use longer-term changes to understand cardiovascular load and recovery.',
    ),
    'sleep_efficiency': MetricDef(
      id: 'sleep_efficiency',
      value: (day) => day.sleepEfficiencyPct,
      readingIcon: Icons.percent_outlined,
      supportsTrend: false,
      title: 'Sleep Efficiency',
      seriesKey: null,
      color: HelioMetricColors.sleep,
      icon: Icons.percent,
      unit: '%',
      note: 'Share of time in bed spent asleep.',
      detail:
          'Computed by the backend as sleep minutes divided by time in bed.',
    ),
  };
}

enum MetricBody { scalar, sleep, recovery, heartRate, temperature, strain }

enum MetricValueStyle { average, statistics, tooltip, axis, minuteAxis }

String formatMetricValue(
  num? value,
  String unit, {
  MetricValueStyle style = MetricValueStyle.average,
}) {
  if (value == null) return '—';
  final decimals = unit == '°C' ||
      (style == MetricValueStyle.statistics && unit.isEmpty) ||
      (style == MetricValueStyle.tooltip &&
          !const ['%', 'ms', 'bpm'].contains(unit))
      ? 1 : 0;
  final text = value.toStringAsFixed(decimals);
  if (style == MetricValueStyle.minuteAxis) {
    return unit == '%' ? '$text%' : text;
  }
  if (style == MetricValueStyle.axis) return text;
  if (style == MetricValueStyle.tooltip &&
      !const ['%', 'ms', 'bpm'].contains(unit)) return text;
  if (style == MetricValueStyle.statistics &&
      const ['bpm', 'br/min'].contains(unit)) return text;
  final separator = (style == MetricValueStyle.statistics &&
      const ['%', '°C'].contains(unit)) ||
      (style == MetricValueStyle.tooltip && unit == '%') ? '' : ' ';
  return unit.isEmpty ? text : '$text$separator$unit';
}

class MetricDef {
  final String id;
  final String title;
  final HealthSeries? seriesKey;
  final Color color;
  final IconData icon;
  final String unit;
  final String note;
  final String detail;
  final num? Function(DayMetric) value;
  final int summaryDecimals;
  final String summarySuffix;
  final bool groupDigits;
  final MetricBody body;
  final MetricKind? progressKind;
  final bool supportsTrend;
  final bool trendFirst;
  final bool showDescription;
  final String? _trendTitle;
  final String? _scalarLabel;
  final Color Function(DayMetric)? colorForDay;
  final String? _readingTitle;
  final IconData? _readingIcon;
  final String? _readingUnit;

  MetricDef({
    required this.id,
    required this.title,
    required this.seriesKey,
    required this.color,
    required this.icon,
    required this.unit,
    required this.note,
    required this.detail,
    required this.value,
    this.summaryDecimals = 0,
    this.summarySuffix = '',
    this.groupDigits = false,
    this.body = MetricBody.scalar,
    this.progressKind,
    this.supportsTrend = true,
    this.trendFirst = false,
    this.showDescription = true,
    String? trendTitle,
    String? scalarLabel,
    this.colorForDay,
    String? readingTitle,
    IconData? readingIcon,
    String? readingUnit,
  }) : _trendTitle = trendTitle, _scalarLabel = scalarLabel,
       _readingTitle = readingTitle, _readingIcon = readingIcon,
       _readingUnit = readingUnit;

  String get trendTitle => _trendTitle ?? title;
  String get scalarLabel => _scalarLabel ?? title.toUpperCase();
  String get readingTitle => _readingTitle ?? title.toUpperCase();
  IconData get readingIcon => _readingIcon ?? icon;
  String get readingUnit => _readingUnit ?? unit;
  bool get showRing => progressKind != null;
  bool get requiresDetail => seriesKey != null ||
      const [MetricBody.heartRate, MetricBody.temperature, MetricBody.strain]
          .contains(body);
  double? progress(DayMetric day) => progressKind == null
      ? null : metricProgress(progressKind!, value(day));
  Color displayColor(DayMetric day) => colorForDay?.call(day) ?? color;

  String summaryValue(DayMetric day) {
    final reading = value(day);
    return reading == null
        ? '—'
        : '${reading.toStringAsFixed(summaryDecimals)}$summarySuffix';
  }

  String? scalarValue(DayMetric? day) {
    final reading = day == null ? null : value(day);
    if (reading == null) return null;
    final text = groupDigits
        ? formatStepCount(reading.toInt())
        : reading.toStringAsFixed(summaryDecimals);
    return unit.isEmpty ? text : '$text${unit == '%' ? '' : ' '}$unit';
  }

  String formatValue(num? value) => formatMetricValue(value, unit);
}

class MetricStats {
  final double? min;
  final double? max;
  final double? avg;
  final int count;

  const MetricStats({this.min, this.max, this.avg, required this.count});

  static MetricStats fromSamples(List<HealthSample> samples) =>
      _fromValues(samples.map((sample) => sample.value));

  static MetricStats fromTemp(List<TempSample> samples) =>
      _fromValues(samples.map((sample) => sample.celsius));

  static MetricStats fromHeartRate(List<HeartRateSample> samples) =>
      _fromValues(samples.map((sample) => sample.bpm.toDouble()));

  static MetricStats _fromValues(Iterable<double> values) {
    double? min;
    double? max;
    var sum = 0.0;
    var count = 0;
    for (final value in values) {
      if (min == null || value < min) min = value;
      if (max == null || value > max) max = value;
      sum += value;
      count++;
    }
    return MetricStats(
      min: min, max: max, avg: count == 0 ? null : sum / count, count: count,
    );
  }
}
