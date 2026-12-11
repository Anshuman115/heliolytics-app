import 'package:json_annotation/json_annotation.dart';

part 'strap_wake_alarm.g.dart';

/// The strap's wake alarm, the alarm the sleep page's Wake buzz row draws.
/// The app cannot read or write strap alarms yet, so every value comes from
/// the `strap-wake-alarm` capability fixture until that source exists.
@JsonSerializable()
class StrapWakeAlarm {
  const StrapWakeAlarm({
    this.enabled,
    this.time,
    this.daysMask,
    this.patternName,
    this.patternOnOffMs,
    this.onStrap,
  });

  /// Null when the strap settings cannot be read.
  @JsonKey(includeIfNull: false)
  final bool? enabled;

  /// The buzz time, local `HH:MM`.
  @JsonKey(includeIfNull: false)
  final String? time;

  /// Seven flags, Monday first, for the days the alarm repeats.
  @JsonKey(includeIfNull: false)
  final String? daysMask;

  /// The name of the buzz pattern the row draws, for example `Rise`.
  @JsonKey(includeIfNull: false)
  final String? patternName;

  /// The pattern as alternating on and off durations in milliseconds.
  @JsonKey(includeIfNull: false)
  final List<int>? patternOnOffMs;

  /// True when the strap holds the alarm; false when it was lost.
  @JsonKey(includeIfNull: false)
  final bool? onStrap;

  factory StrapWakeAlarm.fromJson(Map<String, dynamic> json) =>
      _$StrapWakeAlarmFromJson(json);

  Map<String, dynamic> toJson() => _$StrapWakeAlarmToJson(this);
}
