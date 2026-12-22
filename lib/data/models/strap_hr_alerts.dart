import 'package:json_annotation/json_annotation.dart';

part 'strap_hr_alerts.g.dart';

/// How often the strap measures heart rate, from the measuring interval the
/// Heart-rate alerts page draws. Continuous and 1 min let the alert buzz;
/// 5, 10 and 30 min pause it.
enum HrMeasuringInterval {
  continuous,
  every1Min,
  every5Min,
  every10Min,
  every30Min,
}

extension HrMeasuringIntervalX on HrMeasuringInterval {
  /// The interval's key in the capability fixture.
  String get key => switch (this) {
    HrMeasuringInterval.continuous => 'continuous',
    HrMeasuringInterval.every1Min => 'every1Min',
    HrMeasuringInterval.every5Min => 'every5Min',
    HrMeasuringInterval.every10Min => 'every10Min',
    HrMeasuringInterval.every30Min => 'every30Min',
  };

  /// True when alerts can buzz at this interval: Continuous or 1 min.
  bool get alertsOn =>
      this == HrMeasuringInterval.continuous ||
      this == HrMeasuringInterval.every1Min;
}

/// The strap heart-rate alert settings.
///
/// No heart-rate alert protocol exists yet, so every value comes from the
/// `strap-hr-alerts` capability fixture, not from the strap. The band the
/// page draws runs from 40 to 200 bpm; 0 switches an alert off.
@JsonSerializable()
class StrapHrAlerts {
  const StrapHrAlerts({
    required this.bandMinBpm,
    required this.bandMaxBpm,
    required this.lowBpm,
    required this.highBpm,
    required this.measuringInterval,
  });

  /// The lowest bpm the band track draws.
  final int bandMinBpm;

  /// The highest bpm the band track draws.
  final int bandMaxBpm;

  /// Buzz below this many bpm; 0 is off.
  final int lowBpm;

  /// Buzz above this many bpm; 0 is off.
  final int highBpm;

  /// How often the strap measures heart rate.
  final HrMeasuringInterval measuringInterval;

  /// Copies the settings with the given changes.
  StrapHrAlerts copyWith({
    int? bandMinBpm,
    int? bandMaxBpm,
    int? lowBpm,
    int? highBpm,
    HrMeasuringInterval? measuringInterval,
  }) => StrapHrAlerts(
    bandMinBpm: bandMinBpm ?? this.bandMinBpm,
    bandMaxBpm: bandMaxBpm ?? this.bandMaxBpm,
    lowBpm: lowBpm ?? this.lowBpm,
    highBpm: highBpm ?? this.highBpm,
    measuringInterval: measuringInterval ?? this.measuringInterval,
  );

  factory StrapHrAlerts.fromJson(Map<String, dynamic> json) =>
      _$StrapHrAlertsFromJson(json);

  Map<String, dynamic> toJson() => _$StrapHrAlertsToJson(this);
}

/// Reads a measuring interval key; an unknown key is a malformed fixture.
HrMeasuringInterval hrMeasuringIntervalFromJson(Object? value) {
  for (final interval in HrMeasuringInterval.values) {
    if (interval.key == value) return interval;
  }
  throw ArgumentError.value(
    value,
    'measuringInterval',
    'unknown measuring interval',
  );
}

/// Writes a measuring interval key.
String hrMeasuringIntervalToJson(HrMeasuringInterval interval) => interval.key;
