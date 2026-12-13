// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_battery_reminder.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapBatteryReminder _$StrapBatteryReminderFromJson(
  Map<String, dynamic> json,
) => StrapBatteryReminder(
  enabled: json['enabled'] as bool?,
  sentAt: _$JsonConverterFromJson<String, DateTime>(
    json['sentAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  snoozedAt: _$JsonConverterFromJson<String, DateTime>(
    json['snoozedAt'],
    const UtcDateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$StrapBatteryReminderToJson(
  StrapBatteryReminder instance,
) => <String, dynamic>{
  'enabled': ?instance.enabled,
  'sentAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.sentAt,
    const UtcDateTimeConverter().toJson,
  ),
  'snoozedAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.snoozedAt,
    const UtcDateTimeConverter().toJson,
  ),
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
