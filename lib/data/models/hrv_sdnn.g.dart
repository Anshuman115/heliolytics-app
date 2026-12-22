// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hrv_sdnn.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HrvSdnn _$HrvSdnnFromJson(Map<String, dynamic> json) => HrvSdnn(
  todayMs: (json['todayMs'] as num?)?.toDouble(),
  avg7Ms: (json['avg7Ms'] as num?)?.toDouble(),
  avg30Ms: (json['avg30Ms'] as num?)?.toDouble(),
  days7: (json['days7'] as num?)?.toInt(),
  days30: (json['days30'] as num?)?.toInt(),
  min7Ms: (json['min7Ms'] as num?)?.toDouble(),
  max7Ms: (json['max7Ms'] as num?)?.toDouble(),
  min30Ms: (json['min30Ms'] as num?)?.toDouble(),
  max30Ms: (json['max30Ms'] as num?)?.toDouble(),
  usualLow7Ms: (json['usualLow7Ms'] as num?)?.toDouble(),
  usualHigh7Ms: (json['usualHigh7Ms'] as num?)?.toDouble(),
  usualLow30Ms: (json['usualLow30Ms'] as num?)?.toDouble(),
  usualHigh30Ms: (json['usualHigh30Ms'] as num?)?.toDouble(),
);

Map<String, dynamic> _$HrvSdnnToJson(HrvSdnn instance) => <String, dynamic>{
  'todayMs': instance.todayMs,
  'avg7Ms': instance.avg7Ms,
  'avg30Ms': instance.avg30Ms,
  'days7': instance.days7,
  'days30': instance.days30,
  'min7Ms': instance.min7Ms,
  'max7Ms': instance.max7Ms,
  'min30Ms': instance.min30Ms,
  'max30Ms': instance.max30Ms,
  'usualLow7Ms': instance.usualLow7Ms,
  'usualHigh7Ms': instance.usualHigh7Ms,
  'usualLow30Ms': instance.usualLow30Ms,
  'usualHigh30Ms': instance.usualHigh30Ms,
};
