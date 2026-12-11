// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_wake_alarm.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapWakeAlarm _$StrapWakeAlarmFromJson(Map<String, dynamic> json) =>
    StrapWakeAlarm(
      enabled: json['enabled'] as bool?,
      onStrap: json['onStrap'] as bool?,
    );

Map<String, dynamic> _$StrapWakeAlarmToJson(StrapWakeAlarm instance) =>
    <String, dynamic>{
      'enabled': ?instance.enabled,
      'onStrap': ?instance.onStrap,
    };
