import 'package:json_annotation/json_annotation.dart';

part 'regularity_day.g.dart';

/// The user's usual sleep onset and wake times in local clock time.
@JsonSerializable()
class RegularityUsual {
  const RegularityUsual({this.onset, this.wake});

  final String? onset;
  final String? wake;

  factory RegularityUsual.fromJson(Map<String, dynamic> json) =>
      _$RegularityUsualFromJson(json);

  Map<String, dynamic> toJson() => _$RegularityUsualToJson(this);
}

/// One night's onset, wake and regularity score.
@JsonSerializable()
class RegularityNight {
  const RegularityNight({
    required this.dayKey,
    this.onset,
    this.wake,
    this.score,
  });

  final String dayKey;
  final String? onset;
  final String? wake;
  final int? score;

  factory RegularityNight.fromJson(Map<String, dynamic> json) =>
      _$RegularityNightFromJson(json);

  Map<String, dynamic> toJson() => _$RegularityNightToJson(this);
}

/// One night of the 30-night score strip: the night and its regularity score.
@JsonSerializable()
class RegularityNightScore {
  const RegularityNightScore({required this.dayKey, this.score});

  final String dayKey;
  final int? score;

  factory RegularityNightScore.fromJson(Map<String, dynamic> json) =>
      _$RegularityNightScoreFromJson(json);

  Map<String, dynamic> toJson() => _$RegularityNightScoreToJson(this);
}

/// `GET /api/regularity?date=YYYY-MM-DD`: the Sleep Regularity Index for the
/// last seven nights, the nights behind it and the 30-night score strip.
@JsonSerializable()
class RegularityDay {
  const RegularityDay({
    required this.dayKey,
    this.index,
    this.nightsUsed = 0,
    this.minNights = 5,
    this.usual,
    this.nights = const [],
    this.series30 = const [],
  });

  final String dayKey;

  /// The index, 0 to 100; null while fewer than [minNights] are worn.
  final int? index;
  @JsonKey(defaultValue: 0)
  final int nightsUsed;
  @JsonKey(defaultValue: 5)
  final int minNights;
  final RegularityUsual? usual;

  /// The seven nights the bed-and-wake chart draws.
  @JsonKey(defaultValue: <RegularityNight>[])
  final List<RegularityNight> nights;

  /// The last 30 nights' scores, oldest first, for the 30-night strip.
  @JsonKey(defaultValue: <RegularityNightScore>[])
  final List<RegularityNightScore> series30;

  factory RegularityDay.fromJson(Map<String, dynamic> json) =>
      _$RegularityDayFromJson(json);

  Map<String, dynamic> toJson() => _$RegularityDayToJson(this);
}
