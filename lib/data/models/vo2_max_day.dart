import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/coverage.dart';

part 'vo2_max_day.g.dart';

/// Where the day's headline number comes from.
@JsonEnum(fieldRename: FieldRename.snake)
enum Vo2MaxOrigin { strapWorkout, strapLastValid, profile }

/// Why there is no estimate from the profile, in the order the server checks.
@JsonEnum(fieldRename: FieldRename.snake)
enum Vo2MaxWithheldReason {
  needsBirthDate,
  ageOutOfRange,
  needsSex,
  needsBody,
  confirmBody,
  needsActivity,
  confirmActivity,
  notApplicable,
  preparing,
  notEnoughNights,
  unknown,
}

/// One band of the age and sex scale.
@JsonSerializable()
class Vo2MaxBand {
  const Vo2MaxBand({this.label, this.low, this.high});

  /// The band's name: Low, Fair, Good, Great or Top.
  final String? label;

  /// The band's edges in ml/kg/min; [low] is null for the bottom band and
  /// [high] for the top one.
  final double? low;
  final double? high;

  factory Vo2MaxBand.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxBandFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxBandToJson(this);
}

/// The five bands for the user's age and sex.
@JsonSerializable()
class Vo2MaxScale {
  const Vo2MaxScale({this.caption, this.bands = const []});

  /// Which group the bands were picked for, e.g. `FOR MEN 30–39`.
  final String? caption;

  /// The bands, low to top.
  final List<Vo2MaxBand> bands;

  factory Vo2MaxScale.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxScaleFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxScaleToJson(this);
}

/// The ages the profile estimate's fitness level is typical of.
@JsonSerializable()
class Vo2MaxFitnessAge {
  const Vo2MaxFitnessAge({required this.low, required this.high});

  final int low;
  final int high;

  factory Vo2MaxFitnessAge.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxFitnessAgeFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxFitnessAgeToJson(this);
}

/// The failed check that withholds the profile estimate, with its counts for
/// `not_enough_nights`.
@JsonSerializable()
class Vo2MaxWithheld {
  const Vo2MaxWithheld({required this.reason, this.have, this.need});

  @JsonKey(unknownEnumValue: Vo2MaxWithheldReason.unknown)
  final Vo2MaxWithheldReason reason;
  final int? have;
  final int? need;

  factory Vo2MaxWithheld.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxWithheldFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxWithheldToJson(this);
}

/// The weekly estimate from the profile and the sleeping heart rate. It is a
/// range, never a measurement.
@JsonSerializable()
class Vo2MaxProfile {
  const Vo2MaxProfile({
    this.asOf,
    this.value,
    this.low,
    this.high,
    this.band,
    this.fitnessAge,
    this.restingHrBpm,
    this.nights,
    this.withheld,
  });

  /// The first day of the week the estimate is for.
  final String? asOf;

  /// The middle of the range.
  final double? value;
  final double? low;
  final double? high;
  final Vo2MaxBand? band;
  final Vo2MaxFitnessAge? fitnessAge;
  final double? restingHrBpm;
  final Coverage? nights;
  final Vo2MaxWithheld? withheld;

  factory Vo2MaxProfile.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxProfileFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxProfileToJson(this);
}

/// The dot weight of one day on the 30-day strip: a value arrived that day, or
/// the last one was carried.
enum Vo2MaxDayWeight {
  @JsonValue('new')
  newEstimate,
  @JsonValue('carried')
  carried,
}

/// One strap workout with a value.
@JsonSerializable()
class Vo2MaxSource {
  const Vo2MaxSource({
    required this.activityId,
    required this.dayKey,
    required this.value,
    this.sportName,
  });

  final String activityId;
  final String dayKey;
  final double value;
  final String? sportName;

  factory Vo2MaxSource.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxSourceFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxSourceToJson(this);
}

/// One day of the last 30 days, strap workout values only.
@JsonSerializable()
class Vo2MaxDayTotal {
  const Vo2MaxDayTotal({required this.dayKey, this.value, this.classification});

  final String dayKey;
  final double? value;

  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final Vo2MaxDayWeight? classification;

  factory Vo2MaxDayTotal.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxDayTotalToJson(this);
}

/// `GET /api/vo2max?date=YYYY-MM-DD`.
@JsonSerializable()
class Vo2MaxDay {
  const Vo2MaxDay({
    required this.dayKey,
    this.unit,
    this.source,
    this.value,
    this.low,
    this.high,
    this.valueDay,
    this.activityId,
    this.band,
    this.scale,
    this.profile,
    this.sources = const [],
    this.totals30 = const [],
  });

  final String dayKey;
  final String? unit;

  /// Null when there is no number at all.
  final Vo2MaxOrigin? source;

  /// The headline in ml/kg/min. For [Vo2MaxOrigin.profile] it is the middle of
  /// [low] to [high], and only the range is shown.
  final double? value;
  final double? low;
  final double? high;

  /// The day of the workout, the day the strap sent its last valid value, or
  /// the profile estimate's `asOf`.
  final String? valueDay;

  /// The workout behind a [Vo2MaxOrigin.strapWorkout] value.
  final String? activityId;

  /// The band [value] falls in.
  final Vo2MaxBand? band;
  final Vo2MaxScale? scale;
  final Vo2MaxProfile? profile;

  /// The newest strap workouts with a value, newest first.
  final List<Vo2MaxSource> sources;

  /// The last 30 days, oldest first.
  final List<Vo2MaxDayTotal> totals30;

  factory Vo2MaxDay.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxDayFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxDayToJson(this);
}
