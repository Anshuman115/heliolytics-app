import 'package:json_annotation/json_annotation.dart';

part 'vo2_max_day.g.dart';

/// One band of the age and sex scale under the hero value.
@JsonSerializable()
class Vo2MaxBand {
  const Vo2MaxBand({this.label, this.low, this.high});

  /// The band's name: Low, Fair, Good, Great or Top.
  final String? label;

  /// The band's edges in ml/kg/min; [high] is null for the open top band.
  final double? low;
  final double? high;

  factory Vo2MaxBand.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxBandFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxBandToJson(this);
}

/// The five bands for the user's age and sex, with the caption that says which
/// group they belong to.
@JsonSerializable()
class Vo2MaxScale {
  const Vo2MaxScale({this.caption, this.bands = const []});

  /// Which group the bands were picked for, e.g. `FOR MEN 30–39`.
  final String? caption;

  /// The bands, low to top.
  @JsonKey(defaultValue: <Vo2MaxBand>[])
  final List<Vo2MaxBand> bands;

  factory Vo2MaxScale.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxScaleFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxScaleToJson(this);
}

/// The dot weight the server gives one day on the 30-day strip: an estimate
/// arrived that day, or the last one was carried. Absent until the server
/// sends it.
enum Vo2MaxDayWeight {
  @JsonValue('new')
  newEstimate,
  @JsonValue('carried')
  carried,
}

/// One workout that fed an estimate, as the source sheet lists it and the
/// chart plots it.
@JsonSerializable()
class Vo2MaxSource {
  const Vo2MaxSource({required this.dayKey, this.value, this.sportName});

  final String dayKey;

  /// The estimate after this workout; null when the workout carried the last
  /// one.
  final double? value;
  final String? sportName;

  factory Vo2MaxSource.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxSourceFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxSourceToJson(this);
}

/// One day of the last 30 days.
@JsonSerializable()
class Vo2MaxDayTotal {
  const Vo2MaxDayTotal({required this.dayKey, this.value, this.classification});

  final String dayKey;

  /// The estimate the day carried.
  final double? value;

  /// The server's dot weight for the 30-day strip; null until it is served.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final Vo2MaxDayWeight? classification;

  factory Vo2MaxDayTotal.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxDayTotalToJson(this);
}

/// `GET /api/vo2max?date=YYYY-MM-DD`: the carried value for the day, the band
/// it falls in for the user's age and sex, and why it may be missing.
@JsonSerializable()
class Vo2MaxDay {
  const Vo2MaxDay({
    required this.dayKey,
    this.value,
    this.unit,
    this.sourceWorkoutIds = const [],
    this.band,
    this.scale,
    this.fitnessAgeYears,
    this.reason,
    this.sources = const [],
    this.totals30 = const [],
  });

  final String dayKey;

  /// The estimate in ml/kg/min; null when there is no estimate.
  final double? value;
  final String? unit;
  @JsonKey(defaultValue: <String>[])
  final List<String> sourceWorkoutIds;

  /// The band the value falls in for the user's age and sex, and its edges.
  final Vo2MaxBand? band;

  /// The bands drawn under the hero value; null when the profile cannot place
  /// the user.
  @JsonKey(includeIfNull: false)
  final Vo2MaxScale? scale;

  /// The age this estimate is good for, drawn as `Good for 34` beside the hero
  /// value; null when there is no estimate.
  @JsonKey(includeIfNull: false)
  final int? fitnessAgeYears;

  /// `noEstimate` when there is no value, `needsProfile` when the profile
  /// cannot place the user (a carried value may still be present, with no
  /// band and no scale), null otherwise.
  final String? reason;

  /// The workouts behind the estimate, newest first, as the source sheet lists
  /// them; its length is the runs count.
  @JsonKey(defaultValue: <Vo2MaxSource>[])
  final List<Vo2MaxSource> sources;

  /// The last 30 days, oldest first: the chart line and the strip under it.
  @JsonKey(defaultValue: <Vo2MaxDayTotal>[])
  final List<Vo2MaxDayTotal> totals30;

  factory Vo2MaxDay.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxDayFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxDayToJson(this);
}
