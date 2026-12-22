import 'package:json_annotation/json_annotation.dart';

part 'heart_points_day.g.dart';

/// One source of the day's heart points.
@JsonSerializable()
class HeartPointsSource {
  const HeartPointsSource({
    required this.kind,
    this.label,
    this.points = 0,
    this.refId,
  });

  /// `workout` or `walking`.
  final String kind;
  final String? label;
  @JsonKey(defaultValue: 0)
  final int points;

  /// The workout the source belongs to, when it is a workout.
  @JsonKey(includeIfNull: false)
  final String? refId;

  factory HeartPointsSource.fromJson(Map<String, dynamic> json) =>
      _$HeartPointsSourceFromJson(json);

  Map<String, dynamic> toJson() => _$HeartPointsSourceToJson(this);
}

/// One day's heart points in the seven-day bar row.
@JsonSerializable()
class HeartPointsPerDay {
  const HeartPointsPerDay({required this.dayKey, this.points});

  final String dayKey;
  final int? points;

  factory HeartPointsPerDay.fromJson(Map<String, dynamic> json) =>
      _$HeartPointsPerDayFromJson(json);

  Map<String, dynamic> toJson() => _$HeartPointsPerDayToJson(this);
}

/// One day of the rolling seven-day total.
@JsonSerializable()
class HeartPointsDayTotal {
  const HeartPointsDayTotal({required this.dayKey, this.total7});

  final String dayKey;
  final int? total7;

  factory HeartPointsDayTotal.fromJson(Map<String, dynamic> json) =>
      _$HeartPointsDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$HeartPointsDayTotalToJson(this);
}

/// `GET /api/heart-points?date=YYYY-MM-DD`: the day's points, the rolling
/// seven-day total and the sources behind it.
@JsonSerializable()
class HeartPointsDay {
  const HeartPointsDay({
    required this.dayKey,
    this.points,
    this.total7,
    this.aim = 100,
    this.sources = const [],
    this.days7 = const [],
    this.series30 = const [],
  });

  final String dayKey;
  final int? points;
  final int? total7;
  @JsonKey(defaultValue: 100)
  final int aim;
  @JsonKey(defaultValue: <HeartPointsSource>[])
  final List<HeartPointsSource> sources;

  /// The points of each of the last seven days, oldest first.
  @JsonKey(defaultValue: <HeartPointsPerDay>[])
  final List<HeartPointsPerDay> days7;
  @JsonKey(defaultValue: <HeartPointsDayTotal>[])
  final List<HeartPointsDayTotal> series30;

  factory HeartPointsDay.fromJson(Map<String, dynamic> json) =>
      _$HeartPointsDayFromJson(json);

  Map<String, dynamic> toJson() => _$HeartPointsDayToJson(this);
}
