import 'package:heliolytics/app/data/models/hrv_sdnn.dart';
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

  /// Resting heart rate only: the 30-day mean and today's move from it.
  final double? baseline;
  final double? delta;

  /// Heart rate only: the instant of the latest reading.
  final DateTime? latestAt;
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
  });

  final String fromDayKey;
  final String toDayKey;
  final double? today;
  final double? average;
  final double? min;
  final double? max;
  final int daysWithData;
  final List<TrendPoint> points;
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
