import 'package:json_annotation/json_annotation.dart';

part 'distance_day.g.dart';

/// One hour's distance, split by phone route and step estimate.
@JsonSerializable()
class DistanceHour {
  const DistanceHour({required this.hour, this.routeM = 0, this.stepM = 0});

  final int hour;
  @JsonKey(defaultValue: 0)
  final double routeM;
  @JsonKey(defaultValue: 0)
  final double stepM;

  factory DistanceHour.fromJson(Map<String, dynamic> json) =>
      _$DistanceHourFromJson(json);

  Map<String, dynamic> toJson() => _$DistanceHourToJson(this);
}

/// One day of the last 30 days.
@JsonSerializable()
class DistanceDayTotal {
  const DistanceDayTotal({required this.dayKey, this.m});

  final String dayKey;
  final double? m;

  factory DistanceDayTotal.fromJson(Map<String, dynamic> json) =>
      _$DistanceDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$DistanceDayTotalToJson(this);
}

/// `GET /api/distance?date=YYYY-MM-DD`: the day's distance and the sources it
/// came from.
@JsonSerializable()
class DistanceDay {
  const DistanceDay({
    required this.dayKey,
    this.totalM,
    this.hourly = const [],
    this.strideM,
    this.routeIds = const [],
    this.totals30 = const [],
  });

  final String dayKey;
  final double? totalM;
  @JsonKey(defaultValue: <DistanceHour>[])
  final List<DistanceHour> hourly;
  final double? strideM;
  @JsonKey(defaultValue: <String>[])
  final List<String> routeIds;
  @JsonKey(defaultValue: <DistanceDayTotal>[])
  final List<DistanceDayTotal> totals30;

  factory DistanceDay.fromJson(Map<String, dynamic> json) =>
      _$DistanceDayFromJson(json);

  Map<String, dynamic> toJson() => _$DistanceDayToJson(this);
}
