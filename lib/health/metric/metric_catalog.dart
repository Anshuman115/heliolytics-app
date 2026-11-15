import 'package:flutter/material.dart';
import 'package:heliolytics/health/metric/recovery_colors.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/temp_sample.dart';
import 'package:heliolytics/health/data/hr_sample.dart';
import 'package:heliolytics/health/metric/metric_progress.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

class MetricCatalog {

  static MetricDef? byId(String id) => _all[id];

  static final readiness = MetricDef(
      id: 'readiness',
      value: (day) => day.readiness,
      body: MetricBody.recovery,
      showDescription: false,
      progressKind: MetricKind.readiness,
      summarySuffix: '%',
      colorForDay: (day) => day.readinessBand?.color ?? HelioColors.textMuted,
      title: 'Recovery',
      seriesKey: null,
      color: HelioColors.readiness,
      icon: Icons.bolt,
      unit: '',
      detail:
          'HRV is the biggest driver, then resting HR, sleep, and breathing rate — each compared to your own ~7–60 day baseline. Compare to yourself, not others. Use it to decide how hard to push today.',
  );
  static final sleep = MetricDef(
      id: 'sleep',
      value: (day) => day.sleepScore,
      body: MetricBody.sleep,
      progressKind: MetricKind.sleep,
      ringSuffix: '%',
      averageFormat: const MetricNumberFormat(suffix: '%'),
      title: 'Sleep',
      seriesKey: null,
      color: HelioColors.sleepBlue,
      icon: Icons.bedtime,
      unit: '',
      detail:
          'Score reflects duration and architecture. Deep and REM support recovery; light sleep is transitional.',
  );
  static final stress = MetricDef(
      id: 'stress',
      value: (day) => day.stressAvg,
      summaryDecimals: 1,
      statisticsFormat: const MetricNumberFormat(decimals: 1),
      title: 'Stress',
      seriesKey: HealthSeries.stress,
      color: HelioColors.stress,
      icon: Icons.psychology,
      unit: '',
      detail:
          'Derived from HR variability patterns during the day. Spikes often align with meetings, workouts, or poor sleep.',
  );
  static final hrv = MetricDef(
      id: 'hrv',
      value: (day) => day.hrvRmssd,
      summaryDecimals: 1,
      tooltipFormat: const MetricNumberFormat(suffix: 'ms', separator: ' '),
      trendTitle: 'Heart rate variability',
      readingIcon: Icons.monitor_heart_outlined,
      trendFirst: true,
      title: 'HRV',
      seriesKey: HealthSeries.hrv,
      color: HelioColors.hrv,
      icon: Icons.favorite,
      unit: 'ms',
      detail:
          'Measured during sleep and rest. Track your personal baseline — compare to yourself, not others.',
  );
  static final restingHr = MetricDef(
      id: 'rhr',
      value: (day) => day.restingHr,
      summaryDecimals: 1,
      statisticsFormat: const MetricNumberFormat(),
      tooltipFormat: const MetricNumberFormat(suffix: 'bpm', separator: ' '),
      trendTitle: 'Resting heart rate',
      signalTitle: 'Resting heart rate',
      readingTitle: 'RHR',
      readingIcon: Icons.favorite_outline,
      trendFirst: true,
      title: 'Resting HR',
      seriesKey: null,
      color: HelioColors.restingHr,
      icon: Icons.monitor_heart,
      unit: 'bpm',
      detail:
          'Compared with your own nights, a sustained rise can accompany '
          'illness, poor sleep, or accumulated fatigue. '
          'It is not a diagnosis.',
  );
  static final continuousHr = MetricDef(
      id: 'continuous_hr',
      value: (day) => day.avgHr,
      summaryDecimals: 1,
      statisticsFormat: const MetricNumberFormat(),
      tooltipFormat: const MetricNumberFormat(suffix: 'bpm', separator: ' '),
      body: MetricBody.heartRate,
      supportsTrend: false,
      title: 'Heart rate',
      seriesKey: null,
      color: HelioColors.restingHr,
      icon: Icons.favorite,
      unit: 'bpm',
      detail:
          'The backend stores one heart-rate value per measured minute. '
          'Gaps mean the strap measured nothing in those minutes.',
  );
  static final spo2 = MetricDef(
      id: 'spo2',
      value: (day) => day.hasMeasuredSpo2 ? day.spo2Avg : null,
      showReadingWithoutValue: false,
      summaryDecimals: 1,
      unitSeparator: '',
      statisticsFormat: const MetricNumberFormat(suffix: '%'),
      tooltipFormat: const MetricNumberFormat(suffix: '%'),
      minuteAxisFormat: const MetricNumberFormat(suffix: '%'),
      trendTitle: 'Blood oxygen',
      signalTitle: 'Blood oxygen',
      readingTitle: 'BLOOD OXYGEN (SPO₂)',
      readingIcon: Icons.water_drop_outlined,
      trendFirst: true,
      title: 'SpO₂',
      seriesKey: HealthSeries.spo2,
      color: HelioColors.spo2,
      icon: Icons.air,
      unit: '%',
      detail:
          'Typical healthy range is 95–100%. Sustained dips warrant medical follow-up.',
  );
  static final respiratoryRate = MetricDef(
      id: 'resp_rate',
      value: (day) => day.respRate,
      summaryDecimals: 1,
      statisticsFormat: const MetricNumberFormat(),
      readingUnit: 'rpm',
      trendFirst: true,
      title: 'Respiratory rate',
      seriesKey: HealthSeries.resp,
      color: HelioColors.spo2,
      icon: Icons.air,
      unit: 'br/min',
      detail:
          'Stable baseline is personal. Sudden sustained increases can reflect illness or altitude.',
  );
  static final temperature = MetricDef(
      id: 'temperature',
      value: (day) => day.skinTempNightC,
      summaryDecimals: 2,
      readingValue: (day) => day.skinTempDeviationC == null
          ? null
          : '${day.skinTempDeviationC! >= 0 ? '+' : ''}${day.skinTempDeviationC!.toStringAsFixed(2)}',
      averageFormat: const MetricNumberFormat(decimals: 1, suffix: '°C', separator: ' '),
      statisticsFormat: const MetricNumberFormat(decimals: 1, suffix: '°C'),
      tooltipFormat: const MetricNumberFormat(decimals: 2, suffix: '°C'),
      axisFormat: const MetricNumberFormat(decimals: 1),
      minuteAxisFormat: const MetricNumberFormat(decimals: 1, suffix: '°'),
      readingTitle: 'SKIN TEMP (FROM BASELINE)',
      readingIcon: Icons.thermostat_outlined,
      body: MetricBody.temperature,
      trendFirst: true,
      title: 'Skin temperature',
      seriesKey: null,
      color: HelioColors.temperature,
      icon: Icons.thermostat,
      unit: '°C',
      detail:
          'Relative changes vs your baseline matter more than absolute values. Useful for illness and cycle tracking.',
  );
  static final pai = MetricDef(
      id: 'pai',
      value: (day) => day.paiScore,
      progressKind: MetricKind.pai,
      title: 'PAI',
      seriesKey: null,
      color: HelioColors.strainBlue,
      icon: Icons.local_fire_department,
      unit: '',
      detail:
          'PAI is the device score for cardiovascular activity. '
          'It is separate from the Banister TRIMP training load.',
  );
  static final load = MetricDef(
      id: 'load',
      value: (day) => day.trainingLoad,
      summaryDecimals: 1,
      ringTitle: 'Load',
      statisticsFormat: const MetricNumberFormat(decimals: 1),
      body: MetricBody.strain,
      showDescription: false,
      progressKind: MetricKind.load,
      title: 'Training load',
      seriesKey: null,
      color: HelioColors.strainBlue,
      icon: Icons.fitness_center,
      unit: '',
      detail:
          'TRIMP weights each minute by heart-rate reserve relative to your '
          'estimated maximum and resting heart rate. '
          'Missing birth date or sex leaves load unavailable.',
  );
  static final steps = MetricDef(
      id: 'steps',
      value: (day) => day.steps,
      scalarLabel: 'DAY TOTAL',
      groupDigits: true,
      title: 'Steps',
      seriesKey: null,
      color: HelioColors.strainBlue,
      icon: Icons.directions_walk,
      unit: '',
      detail:
          'Includes walking and general movement from the strap accelerometer pipeline.',
  );
  static final calories = MetricDef(
      id: 'calories',
      value: (day) => day.workoutCalories,
      scalarLabel: 'DAY TOTAL',
      readingIcon: Icons.local_fire_department_outlined,
      trendFirst: true,
      title: 'Workout calories',
      seriesKey: null,
      color: HelioColors.strainBlue,
      icon: Icons.local_fire_department,
      unit: 'kcal',
      detail:
          'Only recorded workouts report calories. '
          'This is not total daily energy expenditure.',
  );
  static final averageHr = MetricDef(
      id: 'avg_hr',
      value: (day) => day.avgHr,
      summaryDecimals: 1,
      statisticsFormat: const MetricNumberFormat(),
      tooltipFormat: const MetricNumberFormat(suffix: 'bpm', separator: ' '),
      scalarLabel: 'DAILY AVERAGE',
      readingTitle: 'AVG HEART RATE',
      readingIcon: Icons.favorite_border,
      supportsTrend: false,
      title: 'Average Heart Rate',
      seriesKey: null,
      color: HelioColors.restingHr,
      icon: Icons.favorite,
      unit: 'bpm',
      detail:
          'Daily average across synced heart-rate samples. Use longer-term changes to understand cardiovascular load and recovery.',
  );
  static final sleepEfficiency = MetricDef(
      id: 'sleep_efficiency',
      value: (day) => day.sleepEfficiencyPct,
      unitSeparator: '',
      statisticsFormat: const MetricNumberFormat(suffix: '%'),
      tooltipFormat: const MetricNumberFormat(suffix: '%'),
      minuteAxisFormat: const MetricNumberFormat(suffix: '%'),
      readingIcon: Icons.percent_outlined,
      supportsTrend: false,
      title: 'Sleep Efficiency',
      seriesKey: null,
      color: HelioColors.sleepBlue,
      icon: Icons.percent,
      unit: '%',
      detail:
          'Computed by the backend as sleep minutes divided by time in bed.',
  );
  static final sleepHours = MetricDef(
      id: 'sleep_hours',
      value: (day) => day.sleepMins == null ? null : day.sleepMins! / 60,
      summaryDecimals: 1,
      title: 'Hours of sleep',
      readingIcon: Icons.bedtime_outlined,
      seriesKey: null,
      color: HelioColors.sleepBlue,
      icon: Icons.bedtime_outlined,
      unit: 'h',
      detail: 'Total time asleep during the main sleep session, expressed in hours.',
      showDescription: false,
  );
  static final timeInBed = MetricDef(
      id: 'time_in_bed',
      value: (day) => day.timeInBedMins == null ? null : day.timeInBedMins! / 60,
      summaryDecimals: 1,
      title: 'Time in bed',
      seriesKey: null,
      color: HelioColors.sleepBlue,
      icon: Icons.king_bed_outlined,
      unit: 'h',
      detail: 'Total time in bed during the main sleep session, including awake periods.',
      showDescription: false,
  );

  static final _all = {
    for (final definition in [
      readiness, sleep, stress, hrv, restingHr, continuousHr, spo2,
      respiratoryRate, temperature, pai, load, steps, calories, averageHr,
      sleepEfficiency, sleepHours, timeInBed,
    ]) definition.id: definition,
  };
}

enum MetricBody { scalar, sleep, recovery, heartRate, temperature, strain }

enum MetricValueStyle { average, statistics, tooltip, axis, minuteAxis }

class MetricNumberFormat {
  const MetricNumberFormat({
    this.decimals = 0,
    this.suffix = '',
    this.separator = '',
  });

  final int decimals;
  final String suffix;
  final String separator;

  String format(num value) =>
      '${value.toStringAsFixed(decimals)}$separator$suffix';
}

class MetricDef {
  final String id;
  final String title;
  final HealthSeries? seriesKey;
  final Color color;
  final IconData icon;
  final String unit;
  final String detail;
  final num? Function(DayMetric) value;
  final int summaryDecimals;
  final String summarySuffix;
  final String unitSeparator;
  final String ringSuffix;
  final String? _ringTitle;
  final MetricNumberFormat? averageFormat;
  final MetricNumberFormat? statisticsFormat;
  final MetricNumberFormat tooltipFormat;
  final MetricNumberFormat axisFormat;
  final MetricNumberFormat? minuteAxisFormat;
  final bool groupDigits;
  final MetricBody body;
  final MetricKind? progressKind;
  final bool supportsTrend;
  final bool trendFirst;
  final bool showDescription;
  final bool showReadingWithoutValue;
  final String? _trendTitle;
  final String? _scalarLabel;
  final Color Function(DayMetric)? colorForDay;
  final String? _readingTitle;
  final IconData? _readingIcon;
  final String? _readingUnit;
  final String? _signalTitle;
  final String? Function(DayMetric)? _readingValue;

  MetricDef({
    required this.id,
    required this.title,
    required this.seriesKey,
    required this.color,
    required this.icon,
    required this.unit,
    required this.detail,
    required this.value,
    this.summaryDecimals = 0,
    this.summarySuffix = '',
    this.unitSeparator = ' ',
    this.ringSuffix = '',
    String? ringTitle,
    this.averageFormat,
    this.statisticsFormat,
    this.tooltipFormat = const MetricNumberFormat(decimals: 1),
    this.axisFormat = const MetricNumberFormat(),
    this.minuteAxisFormat,
    this.groupDigits = false,
    this.body = MetricBody.scalar,
    this.progressKind,
    this.supportsTrend = true,
    this.trendFirst = false,
    this.showDescription = true,
    this.showReadingWithoutValue = true,
    String? trendTitle,
    String? scalarLabel,
    this.colorForDay,
    String? readingTitle,
    IconData? readingIcon,
    String? readingUnit,
    String? signalTitle,
    String? Function(DayMetric)? readingValue,
  }) : _trendTitle = trendTitle, _scalarLabel = scalarLabel,
       _readingTitle = readingTitle, _readingIcon = readingIcon,
       _readingUnit = readingUnit, _ringTitle = ringTitle,
       _signalTitle = signalTitle, _readingValue = readingValue;

  String get trendTitle => _trendTitle ?? title;
  String get scalarLabel => _scalarLabel ?? title.toUpperCase();
  String get readingTitle => _readingTitle ?? title.toUpperCase();
  IconData get readingIcon => _readingIcon ?? icon;
  String get readingUnit => _readingUnit ?? unit;
  String get signalTitle => _signalTitle ?? title;
  String? readingValue(DayMetric day) => _readingValue != null
      ? _readingValue(day)
      : value(day) == null ? null : summaryValue(day);
  String get ringTitle => _ringTitle ?? title;
  String ringValue(DayMetric day) =>
      value(day) == null ? '—' : '${summaryValue(day)}$ringSuffix';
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
    return '$text$summarySuffix${unit.isEmpty ? '' : '$unitSeparator$unit'}';
  }

  String formatValue(
    num? value, {
    MetricValueStyle style = MetricValueStyle.average,
  }) {
    if (value == null) return '—';
    final format = switch (style) {
      MetricValueStyle.average => averageFormat,
      MetricValueStyle.statistics => statisticsFormat ?? averageFormat,
      MetricValueStyle.tooltip => tooltipFormat,
      MetricValueStyle.axis => axisFormat,
      MetricValueStyle.minuteAxis => minuteAxisFormat ?? axisFormat,
    };
    return format?.format(value) ??
        '${value.toStringAsFixed(0)}${unit.isEmpty ? '' : ' $unit'}';
  }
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
  static MetricStats fromDays(
    List<DayMetric> days,
    num? Function(DayMetric) select,
  ) => _fromValues(days.map(select).whereType<num>().map((v) => v.toDouble()));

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
