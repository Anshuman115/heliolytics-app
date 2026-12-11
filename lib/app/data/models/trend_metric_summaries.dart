import 'package:heliolytics/app/data/models/hrv_sdnn.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_bands.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';

/// One point of a metric line. [x] is the minute of the IST day for a day
/// chart and the day or bucket index for a range chart.
class TrendChartPoint {
  const TrendChartPoint({required this.x, this.value});

  final double x;
  final double? value;
}

/// A metric's day frame: the served daily value, the series summary and the
/// line points. Missing values stay null.
class MetricDaySummary {
  const MetricDaySummary({
    required this.dayKey,
    this.value,
    this.average,
    this.min,
    this.max,
    this.points = 0,
    this.chart = const [],
    this.baseline,
    this.delta,
    this.latestAt,
    this.hasDay = true,
    this.band,
    this.seriesFailed = false,
  });

  final String dayKey;

  /// The day's own served value: `hrvRmssd`, `restingHr` or `spo2Avg`. For
  /// heart rate this is the latest reading.
  final double? value;
  final double? average;
  final double? min;
  final double? max;

  /// Readings behind the summary.
  final int points;
  final List<TrendChartPoint> chart;

  /// Resting heart rate and Temp only: the 30-day mean. For resting heart
  /// rate [delta] is today's move from it.
  final double? baseline;
  final double? delta;

  /// Heart rate only: the instant of the latest reading.
  final DateTime? latestAt;

  /// Whether the daily-metrics route has a row for this day. False means no
  /// metrics were stored, so a null [value] is no day data and not a missing
  /// reading.
  final bool hasDay;

  /// The day's served readiness band for the day chip. Null when the day is
  /// not scored.
  final ReadinessBand? band;

  /// Whether the minute series request failed. The daily summary stays in
  /// [value] so the screen can draw it alone.
  final bool seriesFailed;
}

/// A metric's range frame (W, M and 6M): the served daily values summarised
/// over the period, with one point per day or per six-month bucket.
class MetricTrendSummary {
  const MetricTrendSummary({
    required this.fromDayKey,
    required this.toDayKey,
    this.today,
    this.average,
    this.min,
    this.max,
    this.daysWithData = 0,
    this.points = const [],
    this.dailyValues = const [],
  });

  final String fromDayKey;
  final String toDayKey;
  final double? today;
  final double? average;
  final double? min;
  final double? max;
  final int daysWithData;
  final List<TrendPoint> points;

  /// One served value per calendar day in the range, oldest first. A day
  /// without a value stays null here; the band rules apply their own zero
  /// fill.
  final List<double?> dailyValues;
}

/// The HRV row's two measures: RMSSD from the existing series, SDNN from the
/// strap.
enum HrvMeasure { rmssd, sdnn }

/// The SDNN frame's data: the served summary for the selected day, the SDNN
/// series points and the RMSSD range beside it.
class SdnnSummary {
  const SdnnSummary({
    required this.fromDayKey,
    required this.toDayKey,
    required this.rmssd,
    this.summary,
    this.points = const [],
  });

  final String fromDayKey;
  final String toDayKey;

  /// The 30-day or 7-day RMSSD summary.
  final MetricTrendSummary rmssd;

  /// The selected day's `hrvSdnn`. Null means no SDNN data yet.
  final HrvSdnn? summary;
  final List<TrendPoint> points;

  bool get hasSummary => summary != null;
}

/// The Temp day frame in ticket 045: the served deviation and its minute
/// series, plus the 30-night count of nights in range.
class TempDaySummary {
  const TempDaySummary({required this.minute, this.nightsInRange});

  /// The day value (`skinTempDeviationC`), the minute series spread and the
  /// 30-night mean baseline.
  final MetricDaySummary minute;

  /// How many of the last 30 nights had a deviation inside plus or minus
  /// 0.5 C. Null when the window holds no reading.
  final int? nightsInRange;
}

/// The Load day frame in ticket 045: the served load, its 30-day baseline, the
/// day's steps and its heart-rate zone dwell time.
class LoadDaySummary {
  const LoadDaySummary({
    required this.metric,
    this.steps,
    this.zones1to3Sec,
    this.zones4to5Sec,
  });

  /// The day value (`trainingLoad`, null as 0) and the 30-day mean and move.
  final MetricDaySummary metric;

  final int? steps;

  /// Seconds in heart-rate zones 1 to 3 for the day. Null when the day has no
  /// heart-rate samples.
  final int? zones1to3Sec;

  /// Seconds in heart-rate zones 4 and 5 for the day. Null when the day has no
  /// heart-rate samples.
  final int? zones4to5Sec;
}

/// One workout's calories on the Calories day frame.
class WorkoutCalories {
  const WorkoutCalories({required this.sportName, required this.kcal});

  final String sportName;
  final int kcal;
}

/// The Calories day frame in ticket 045: the served workout calories, the
/// workouts behind them and the whole day's total.
class CaloriesDaySummary {
  const CaloriesDaySummary({
    required this.metric,
    this.workoutCount = 0,
    this.dayTotalKcal,
    this.workouts = const [],
  });

  /// The day value (`workoutCalories`, null as 0) and the 30-day mean and
  /// move.
  final MetricDaySummary metric;

  /// The served workout count for the day.
  final int workoutCount;

  /// The whole day's calories (`dayCaloriesKcal`), never the workout total.
  final int? dayTotalKcal;

  /// The day's recorded workouts that carry a calorie value, oldest first.
  final List<WorkoutCalories> workouts;
}

/// The rows of the last night that the Sleep hrs, In bed and Efficiency day
/// frames show.
class SleepNightRows {
  const SleepNightRows({
    this.score,
    this.asleepMins,
    this.awakeMins,
    this.inBedMins,
    this.deepPlusRemMins,
    this.efficiencyPct,
    this.lightsOutAt,
    this.wokeAt,
  });

  final int? score;
  final int? asleepMins;
  final int? awakeMins;
  final int? inBedMins;

  /// Deep plus REM minutes. Null unless both stage totals exist.
  final int? deepPlusRemMins;
  final int? efficiencyPct;

  /// The sleep session's start and end instants, from the sleep route.
  final DateTime? lightsOutAt;
  final DateTime? wokeAt;
}

/// The Avg HR day frame in ticket 045: the served day average, the minute
/// series and the day chip.
class AvgHrDaySummary {
  const AvgHrDaySummary({required this.metric, this.mean, this.chip});

  final MetricDaySummary metric;

  /// The 30-day mean avgHr behind the chip and the chart's normal band. Null
  /// when the window holds no reading.
  final double? mean;

  /// Normal within 5 bpm of the 30-day mean, high above it, low below it. Null
  /// when the day or the mean has no value.
  final AvgHrChip? chip;
}

/// The Sleep hrs, In bed or Efficiency day frame in ticket 045.
class SleepMetricDaySummary {
  const SleepMetricDaySummary({
    required this.metric,
    required this.night,
    this.chip,
  });

  /// The day value: `sleepMins`, `timeInBedMins` or `sleepEfficiencyPct`, with
  /// the 30-day mean and move.
  final MetricDaySummary metric;

  /// The last night's rows.
  final SleepNightRows night;

  /// Efficiency only: the day chip. Null for the other sleep frames or when
  /// the day has no efficiency.
  final EfficiencyChip? chip;
}
