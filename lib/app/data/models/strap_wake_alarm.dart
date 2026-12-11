import 'package:json_annotation/json_annotation.dart';

part 'strap_wake_alarm.g.dart';

/// The strap's wake alarm switch, the value the sleep plan's Wake buzz row
/// draws. The app cannot read or write strap alarms yet, so the value comes
/// from the `strap-wake-alarm` capability fixture until that source exists.
@JsonSerializable()
class StrapWakeAlarm {
  const StrapWakeAlarm({this.enabled});

  /// Null when the strap settings cannot be read.
  @JsonKey(includeIfNull: false)
  final bool? enabled;

  factory StrapWakeAlarm.fromJson(Map<String, dynamic> json) =>
      _$StrapWakeAlarmFromJson(json);

  Map<String, dynamic> toJson() => _$StrapWakeAlarmToJson(this);
}
