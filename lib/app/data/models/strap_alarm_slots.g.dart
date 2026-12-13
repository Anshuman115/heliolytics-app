// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_alarm_slots.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapAlarmSlot _$StrapAlarmSlotFromJson(Map<String, dynamic> json) =>
    StrapAlarmSlot(
      id: json['id'] as String,
      time: json['time'] as String,
      daysMask: json['daysMask'] as String,
      enabled: json['enabled'] as bool,
    );

Map<String, dynamic> _$StrapAlarmSlotToJson(StrapAlarmSlot instance) =>
    <String, dynamic>{
      'id': instance.id,
      'time': instance.time,
      'daysMask': instance.daysMask,
      'enabled': instance.enabled,
    };

StrapAlarmSlots _$StrapAlarmSlotsFromJson(Map<String, dynamic> json) =>
    StrapAlarmSlots(
      slots: (json['slots'] as List<dynamic>)
          .map((e) => StrapAlarmSlot.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$StrapAlarmSlotsToJson(StrapAlarmSlots instance) =>
    <String, dynamic>{'slots': instance.slots.map((e) => e.toJson()).toList()};
