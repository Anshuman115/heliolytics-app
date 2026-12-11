import 'package:json_annotation/json_annotation.dart';

part 'active_minutes_day.g.dart';

/// One hour's moderate and vigorous minutes.
@JsonSerializable()
class ActiveMinutesHour {
  const ActiveMinutesHour({
    required this.hour,
    this.moderate = 0,
    this.vigorous = 0,
  });

  final int hour;
  @JsonKey(defaultValue: 0)
  final int moderate;
  @JsonKey(defaultValue: 0)
  final int vigorous;

  factory ActiveMinutesHour.fromJson(Map<String, dynamic> json) =>
      _$ActiveMinutesHourFromJson(json);

  Map<String, dynamic> toJson() => _$ActiveMinutesHourToJson(this);
}

/// One day's moderate and vigorous minutes in the seven-day bar row.
@JsonSerializable()
class ActiveMinutesDaySplit {
  const ActiveMinutesDaySplit({
    required this.dayKey,
    this.moderate,
    this.vigorous,
  });

  final String dayKey;
  final int? moderate;
  final int? vigorous;

  factory ActiveMinutesDaySplit.fromJson(Map<String, dynamic> json) =>
      _$ActiveMinutesDaySplitFromJson(json);

  Map<String, dynamic> toJson() => _$ActiveMinutesDaySplitToJson(this);
}

/// One day of the rolling seven-day weighted total.
@JsonSerializable()
class ActiveMinutesDayTotal {
  const ActiveMinutesDayTotal({required this.dayKey, this.total7});

  final String dayKey;
  final int? total7;

  factory ActiveMinutesDayTotal.fromJson(Map<String, dynamic> json) =>
      _$ActiveMinutesDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$ActiveMinutesDayTotalToJson(this);
}

/// `GET /api/active-minutes?date=YYYY-MM-DD`: the day's moderate and vigorous
/// minutes and the rolling seven-day total against the weekly aim.
@JsonSerializable()
class ActiveMinutesDay {
  const ActiveMinutesDay({
    required this.dayKey,
    this.moderate,
    this.vigorous,
    this.hourly = const [],
    this.total7,
    this.aim = 150,
    this.fromHrMin,
    this.aimMetOn,
    this.days7 = const [],
    this.series30 = const [],
  });

  final String dayKey;
  final int? moderate;
  final int? vigorous;
  @JsonKey(defaultValue: <ActiveMinutesHour>[])
  final List<ActiveMinutesHour> hourly;
  final int? total7;
  @JsonKey(defaultValue: 150)
  final int aim;

  /// The minutes of the day that came from heart rate.
  @JsonKey(includeIfNull: false)
  final int? fromHrMin;

  /// The day the rolling seven-day total reached the aim.
  @JsonKey(includeIfNull: false)
  final String? aimMetOn;

  /// The moderate and vigorous minutes of each of the last seven days,
  /// oldest first.
  @JsonKey(defaultValue: <ActiveMinutesDaySplit>[])
  final List<ActiveMinutesDaySplit> days7;
  @JsonKey(defaultValue: <ActiveMinutesDayTotal>[])
  final List<ActiveMinutesDayTotal> series30;

  factory ActiveMinutesDay.fromJson(Map<String, dynamic> json) =>
      _$ActiveMinutesDayFromJson(json);

  Map<String, dynamic> toJson() => _$ActiveMinutesDayToJson(this);
}
