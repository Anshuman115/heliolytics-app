// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_off_body_reminder.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapOffBodyReminder _$StrapOffBodyReminderFromJson(
  Map<String, dynamic> json,
) => StrapOffBodyReminder(
  buzz: json['buzz'] as bool,
  phoneNote: json['phoneNote'] as bool,
  onWristAt: json['onWristAt'] as String?,
);

Map<String, dynamic> _$StrapOffBodyReminderToJson(
  StrapOffBodyReminder instance,
) => <String, dynamic>{
  'buzz': instance.buzz,
  'phoneNote': instance.phoneNote,
  'onWristAt': ?instance.onWristAt,
};
