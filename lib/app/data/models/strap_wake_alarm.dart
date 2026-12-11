import 'package:json_annotation/json_annotation.dart';

part 'strap_wake_alarm.g.dart';

/// The strap's wake alarm, the alarm the sleep page's Wake buzz row draws.
/// The app cannot read or write strap alarms yet, so every value comes from
/// the `strap-wake-alarm` capability fixture until that source exists.
@JsonSerializable()
class StrapWakeAlarm {
  const StrapWakeAlarm({this.enabled, this.onStrap});

  /// Null when the strap settings cannot be read.
  @JsonKey(includeIfNull: false)
  final bool? enabled;

  /// True when the strap holds the alarm; false when the alarm is not on the
  /// strap.
  @JsonKey(includeIfNull: false)
  final bool? onStrap;

  factory StrapWakeAlarm.fromJson(Map<String, dynamic> json) =>
      _$StrapWakeAlarmFromJson(json);

  Map<String, dynamic> toJson() => _$StrapWakeAlarmToJson(this);
}
