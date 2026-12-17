import 'package:json_annotation/json_annotation.dart';

part 'year_trend.g.dart';

/// One week of a year trend: its start, the weekly average and the days it
/// covers.
@JsonSerializable()
class YearTrendPoint {
  const YearTrendPoint({
    required this.weekStart,
    this.avg,
    this.daysWithData = 0,
  });

  final String weekStart;

  /// Null when the week had no reading. Never zero-filled.
  final double? avg;

  /// Days inside the week that had a reading, 0 to 7.
  @JsonKey(defaultValue: 0)
  final int daysWithData;

  factory YearTrendPoint.fromJson(Map<String, dynamic> json) =>
      _$YearTrendPointFromJson(json);

  Map<String, dynamic> toJson() => _$YearTrendPointToJson(this);
}

/// Week counts by readiness band over the year.
@JsonSerializable()
class YearTrendCounts {
  const YearTrendCounts({this.good = 0, this.fair = 0, this.low = 0});

  @JsonKey(defaultValue: 0)
  final int good;
  @JsonKey(defaultValue: 0)
  final int fair;
  @JsonKey(defaultValue: 0)
  final int low;

  factory YearTrendCounts.fromJson(Map<String, dynamic> json) =>
      _$YearTrendCountsFromJson(json);

  Map<String, dynamic> toJson() => _$YearTrendCountsToJson(this);
}

/// `GET /api/metrics/{id}/trend?range=year`: up to 52 weekly averages over 12
/// months, the band counts and the range.
@JsonSerializable()
class YearTrend {
  const YearTrend({
    required this.metricId,
    required this.range,
    required this.fromDayKey,
    required this.toDayKey,
    required this.counts,
    this.label,
    this.points = const [],
  });

  final String metricId;
  final String range;

  @JsonKey(name: 'from')
  final String fromDayKey;
  @JsonKey(name: 'to')
  final String toDayKey;

  /// The server's range label. Null when it sends none; the screen formats
  /// the range from [fromDayKey] and [toDayKey].
  @JsonKey(includeIfNull: false)
  final String? label;

  /// The weeks of the year, oldest first, so the last point is the current
  /// week. The server sends them newest first.
  final List<YearTrendPoint> points;
  final YearTrendCounts counts;

  /// Weeks with a reading. Weeks without one are still drawn in the chart.
  int get weeksWithData {
    var count = 0;
    for (final point in points) {
      if (point.avg != null) count++;
    }
    return count;
  }

  int get totalWeeks => points.length;

  /// Mean of the weekly averages; null when the year has no reading.
  double? get average {
    var sum = 0.0;
    var count = 0;
    for (final point in points) {
      final avg = point.avg;
      if (avg == null) continue;
      sum += avg;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Lowest weekly average; null when the year has no reading.
  double? get minAverage {
    double? value;
    for (final point in points) {
      final avg = point.avg;
      if (avg == null) continue;
      if (value == null || avg < value) value = avg;
    }
    return value;
  }

  /// Highest weekly average; null when the year has no reading.
  double? get maxAverage {
    double? value;
    for (final point in points) {
      final avg = point.avg;
      if (avg == null) continue;
      if (value == null || avg > value) value = avg;
    }
    return value;
  }

  factory YearTrend.fromJson(Map<String, dynamic> json) {
    final trend = _$YearTrendFromJson(json);
    return YearTrend(
      metricId: trend.metricId,
      range: trend.range,
      fromDayKey: trend.fromDayKey,
      toDayKey: trend.toDayKey,
      counts: trend.counts,
      label: trend.label,
      points: trend.points.reversed.toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    final json = _$YearTrendToJson(this);
    json['points'] = (json['points'] as List<dynamic>).reversed.toList();
    return json;
  }
}

/// The Trends Recovery year frame: the served weekly trend and the TODAY chip.
class RecoveryYearSummary {
  const RecoveryYearSummary({required this.trend, this.today});

  final YearTrend trend;

  /// Today's readiness from daily metrics; null when it is not scored.
  final int? today;
}
