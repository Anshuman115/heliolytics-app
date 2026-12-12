import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'on_your_feet_day.g.dart';

/// One hour's run, walk, stand and sit minutes.
@JsonSerializable()
class OnYourFeetHour {
  const OnYourFeetHour({
    required this.hour,
    this.runMin = 0,
    this.walkMin = 0,
    this.standMin = 0,
    this.sitMin = 0,
  });

  /// The Asia/Kolkata hour, 0 to 23.
  final int hour;
  @JsonKey(defaultValue: 0)
  final int runMin;
  @JsonKey(defaultValue: 0)
  final int walkMin;
  @JsonKey(defaultValue: 0)
  final int standMin;
  @JsonKey(defaultValue: 0)
  final int sitMin;

  factory OnYourFeetHour.fromJson(Map<String, dynamic> json) =>
      _$OnYourFeetHourFromJson(json);

  Map<String, dynamic> toJson() => _$OnYourFeetHourToJson(this);
}

/// A stretch the strap was off the wrist.
@JsonSerializable()
class OnYourFeetOffWrist {
  const OnYourFeetOffWrist({required this.startedAt, required this.endedAt});

  @UtcDateTimeConverter()
  final DateTime startedAt;
  @UtcDateTimeConverter()
  final DateTime endedAt;

  factory OnYourFeetOffWrist.fromJson(Map<String, dynamic> json) =>
      _$OnYourFeetOffWristFromJson(json);

  Map<String, dynamic> toJson() => _$OnYourFeetOffWristToJson(this);
}

/// The day's posture minutes; null when nothing is classified yet.
@JsonSerializable()
class OnYourFeetTotals {
  const OnYourFeetTotals({
    this.walkMin,
    this.standMin,
    this.runMin,
    this.sitMin,
    this.onFeetMin,
    this.longestSitMin,
    this.longestSitStartedAt,
    this.longSit = false,
  });

  final int? walkMin;
  final int? standMin;
  final int? runMin;
  final int? sitMin;

  /// Walk, stand and run minutes added together.
  final int? onFeetMin;

  /// The longest run of sit minutes in the day.
  final int? longestSitMin;

  /// The first minute of the longest sit.
  @UtcDateTimeConverter()
  final DateTime? longestSitStartedAt;

  /// True when the backend marks the day as a long sitting day.
  @JsonKey(defaultValue: false)
  final bool longSit;

  factory OnYourFeetTotals.fromJson(Map<String, dynamic> json) =>
      _$OnYourFeetTotalsFromJson(json);

  Map<String, dynamic> toJson() => _$OnYourFeetTotalsToJson(this);
}

/// How much of the day was recorded and how much of it was off the wrist.
@JsonSerializable()
class OnYourFeetCoverage {
  const OnYourFeetCoverage({this.recordedMin = 0, this.offWristMin = 0});

  @JsonKey(defaultValue: 0)
  final int recordedMin;
  @JsonKey(defaultValue: 0)
  final int offWristMin;

  factory OnYourFeetCoverage.fromJson(Map<String, dynamic> json) =>
      _$OnYourFeetCoverageFromJson(json);

  Map<String, dynamic> toJson() => _$OnYourFeetCoverageToJson(this);
}

/// `GET /api/on-your-feet?date=YYYY-MM-DD`: the day's standing, sitting,
/// walking and running minutes by hour, the longest sit and the stretches the
/// strap was off the wrist.
@JsonSerializable()
class OnYourFeetDay {
  const OnYourFeetDay({
    required this.dayKey,
    this.totals,
    this.coverage,
    this.offWrist = const [],
    this.hourly = const [],
  });

  final String dayKey;

  /// Null when nothing in the day is classified yet.
  @JsonKey(includeIfNull: false)
  final OnYourFeetTotals? totals;
  final OnYourFeetCoverage? coverage;
  @JsonKey(defaultValue: <OnYourFeetOffWrist>[])
  final List<OnYourFeetOffWrist> offWrist;
  @JsonKey(defaultValue: <OnYourFeetHour>[])
  final List<OnYourFeetHour> hourly;

  factory OnYourFeetDay.fromJson(Map<String, dynamic> json) =>
      _$OnYourFeetDayFromJson(json);

  Map<String, dynamic> toJson() => _$OnYourFeetDayToJson(this);
}
