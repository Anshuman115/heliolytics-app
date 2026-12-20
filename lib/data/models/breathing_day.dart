import 'package:json_annotation/json_annotation.dart';

part 'breathing_day.g.dart';

/// The personal band for breathing disturbances per hour.
@JsonSerializable()
class BreathingBand {
  const BreathingBand({this.low, this.high});

  final double? low;
  final double? high;

  factory BreathingBand.fromJson(Map<String, dynamic> json) =>
      _$BreathingBandFromJson(json);

  Map<String, dynamic> toJson() => _$BreathingBandToJson(this);
}

/// One night's events per hour.
@JsonSerializable()
class BreathingNight {
  const BreathingNight({required this.dayKey, this.perHour});

  final String dayKey;
  final double? perHour;

  factory BreathingNight.fromJson(Map<String, dynamic> json) =>
      _$BreathingNightFromJson(json);

  Map<String, dynamic> toJson() => _$BreathingNightToJson(this);
}

/// `GET /api/breathing?date=YYYY-MM-DD`: last night's breathing disturbance
/// count and the nights it is compared with.
@JsonSerializable()
class BreathingDay {
  const BreathingDay({
    required this.dayKey,
    this.events,
    this.perHour,
    this.band,
    this.nights7 = const [],
    this.reason,
  });

  final String dayKey;
  final int? events;
  final double? perHour;
  final BreathingBand? band;
  @JsonKey(defaultValue: <BreathingNight>[])
  final List<BreathingNight> nights7;

  /// Why the value is absent, or null when a value exists.
  final String? reason;

  factory BreathingDay.fromJson(Map<String, dynamic> json) =>
      _$BreathingDayFromJson(json);

  Map<String, dynamic> toJson() => _$BreathingDayToJson(this);
}
