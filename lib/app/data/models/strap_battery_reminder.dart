import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'strap_battery_reminder.g.dart';

/// The 15 percent battery reminder: whether it is on and when it last sent.
/// Nothing sends it yet, so every value comes from the
/// `strap-battery-reminder` capability fixture, never from the strap's
/// battery report.
@JsonSerializable()
class StrapBatteryReminder {
  const StrapBatteryReminder({this.enabled, this.sentAt, this.snoozedAt});

  /// Null when the reminder setting cannot be read.
  @JsonKey(includeIfNull: false)
  final bool? enabled;

  /// When the reminder last sent; null when it never sent.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? sentAt;

  /// When the user last tapped Snooze; null when they never did. It records
  /// the tap only, with no duration attached.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? snoozedAt;

  factory StrapBatteryReminder.fromJson(Map<String, dynamic> json) =>
      _$StrapBatteryReminderFromJson(json);

  Map<String, dynamic> toJson() => _$StrapBatteryReminderToJson(this);
}
