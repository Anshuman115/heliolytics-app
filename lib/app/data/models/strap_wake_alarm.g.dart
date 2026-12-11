// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_wake_alarm.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapWakeAlarm _$StrapWakeAlarmFromJson(Map<String, dynamic> json) =>
    StrapWakeAlarm(
      enabled: json['enabled'] as bool?,
      time: json['time'] as String?,
      daysMask: json['daysMask'] as String?,
      patternName: json['patternName'] as String?,
      patternOnOffMs: (json['patternOnOffMs'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
      onStrap: json['onStrap'] as bool?,
    );

Map<String, dynamic> _$StrapWakeAlarmToJson(StrapWakeAlarm instance) =>
    <String, dynamic>{
      'enabled': ?instance.enabled,
      'time': ?instance.time,
      'daysMask': ?instance.daysMask,
      'patternName': ?instance.patternName,
      'patternOnOffMs': ?instance.patternOnOffMs,
      'onStrap': ?instance.onStrap,
    };
