import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'floors_day.g.dart';

/// One hour's floors.
@JsonSerializable()
class FloorsHour {
  const FloorsHour({required this.hour, this.floors = 0});

  final int hour;
  @JsonKey(defaultValue: 0)
  final int floors;

  factory FloorsHour.fromJson(Map<String, dynamic> json) =>
      _$FloorsHourFromJson(json);

  Map<String, dynamic> toJson() => _$FloorsHourToJson(this);
}

/// One day of the last 30 days and how it compared with the goal.
@JsonSerializable()
class FloorsDayTotal {
  const FloorsDayTotal({
    required this.dayKey,
    this.floors,
    this.classification,
  });

  final String dayKey;
  final int? floors;

  /// `met`, `close` or `low`.
  final String? classification;

  factory FloorsDayTotal.fromJson(Map<String, dynamic> json) =>
      _$FloorsDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$FloorsDayTotalToJson(this);
}

/// `GET /api/floors?date=YYYY-MM-DD`: the day's floors, the hourly series,
/// the goal and the last 30 days.
@JsonSerializable()
class FloorsDay {
  const FloorsDay({
    required this.dayKey,
    this.total,
    this.goal = 10,
    this.goalMetAt,
    this.asOfAt,
    this.hourly = const [],
    this.totals30 = const [],
  });

  final String dayKey;
  final int? total;
  @JsonKey(defaultValue: 10)
  final int goal;

  /// The first minute the day's total reached [goal].
  @UtcDateTimeConverter()
  final DateTime? goalMetAt;

  /// The latest recorded minute.
  @UtcDateTimeConverter()
  final DateTime? asOfAt;

  @JsonKey(defaultValue: <FloorsHour>[])
  final List<FloorsHour> hourly;
  @JsonKey(defaultValue: <FloorsDayTotal>[])
  final List<FloorsDayTotal> totals30;

  factory FloorsDay.fromJson(Map<String, dynamic> json) =>
      _$FloorsDayFromJson(json);

  Map<String, dynamic> toJson() => _$FloorsDayToJson(this);
}
