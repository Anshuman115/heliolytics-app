import 'package:json_annotation/json_annotation.dart';

part 'vo2_max_day.g.dart';

/// The age and sex band a VO2 max value falls in.
@JsonSerializable()
class Vo2MaxBand {
  const Vo2MaxBand({this.label, this.low, this.high});

  final String? label;
  final double? low;
  final double? high;

  factory Vo2MaxBand.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxBandFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxBandToJson(this);
}

/// `GET /api/vo2max?date=YYYY-MM-DD`: the carried value for the day and why it
/// may be missing.
@JsonSerializable()
class Vo2MaxDay {
  const Vo2MaxDay({
    required this.dayKey,
    this.value,
    this.unit,
    this.sourceWorkoutIds = const [],
    this.band,
    this.reason,
  });

  final String dayKey;

  /// The estimate in ml/kg/min; null when there is no estimate.
  final double? value;
  final String? unit;
  @JsonKey(defaultValue: <String>[])
  final List<String> sourceWorkoutIds;
  final Vo2MaxBand? band;

  /// `noEstimate` or `needsProfile`, or null when a value exists.
  final String? reason;

  factory Vo2MaxDay.fromJson(Map<String, dynamic> json) =>
      _$Vo2MaxDayFromJson(json);

  Map<String, dynamic> toJson() => _$Vo2MaxDayToJson(this);
}
