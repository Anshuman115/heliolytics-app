import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'night_vitals.g.dart';

/// One five minute point of a night series, in UTC.
@JsonSerializable()
class NightVitalsPoint {
  const NightVitalsPoint({required this.ts, required this.value});

  @UtcDateTimeConverter()
  final DateTime ts;
  final double value;

  factory NightVitalsPoint.fromJson(Map<String, dynamic> json) =>
      _$NightVitalsPointFromJson(json);

  Map<String, dynamic> toJson() => _$NightVitalsPointToJson(this);
}

/// `GET /api/nights/{date}/vitals`: the night's lowest and average asleep
/// heart rate, its HRV, and the heart rate and breathing lines inside the
/// sleep window.
///
/// The route is not served yet, so a 404 without an error body returns the
/// bundled `night-vitals` fixture. Every field the server may leave out is
/// nullable; a night with no heart rate keeps both series empty.
@JsonSerializable()
class NightVitals {
  const NightVitals({
    required this.dayKey,
    this.sleepStart,
    this.sleepEnd,
    this.hrMin,
    this.hrMinAt,
    this.hrAvgAsleep,
    this.hrv,
    this.hrSeries = const [],
    this.breathSeries = const [],
  });

  final String dayKey;

  /// When sleep began and ended, in UTC.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? sleepStart;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? sleepEnd;

  /// The lowest heart rate asleep and when it happened.
  @JsonKey(includeIfNull: false)
  final int? hrMin;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? hrMinAt;

  /// The average heart rate asleep across the night.
  @JsonKey(includeIfNull: false)
  final int? hrAvgAsleep;

  /// The night's HRV, in milliseconds.
  @JsonKey(includeIfNull: false)
  final double? hrv;

  /// The heart rate line, one point every five minutes.
  @JsonKey(defaultValue: <NightVitalsPoint>[])
  final List<NightVitalsPoint> hrSeries;

  /// The breathing rate line, inside the sleep window.
  @JsonKey(defaultValue: <NightVitalsPoint>[])
  final List<NightVitalsPoint> breathSeries;

  factory NightVitals.fromJson(Map<String, dynamic> json) =>
      _$NightVitalsFromJson(json);

  Map<String, dynamic> toJson() => _$NightVitalsToJson(this);
}
