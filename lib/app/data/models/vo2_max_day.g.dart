// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vo2_max_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Vo2MaxBand _$Vo2MaxBandFromJson(Map<String, dynamic> json) => Vo2MaxBand(
  label: json['label'] as String?,
  low: (json['low'] as num?)?.toDouble(),
  high: (json['high'] as num?)?.toDouble(),
);

Map<String, dynamic> _$Vo2MaxBandToJson(Vo2MaxBand instance) =>
    <String, dynamic>{
      'label': instance.label,
      'low': instance.low,
      'high': instance.high,
    };

Vo2MaxDay _$Vo2MaxDayFromJson(Map<String, dynamic> json) => Vo2MaxDay(
  dayKey: json['dayKey'] as String,
  value: (json['value'] as num?)?.toDouble(),
  unit: json['unit'] as String?,
  sourceWorkoutIds:
      (json['sourceWorkoutIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  band: json['band'] == null
      ? null
      : Vo2MaxBand.fromJson(json['band'] as Map<String, dynamic>),
  reason: json['reason'] as String?,
);

Map<String, dynamic> _$Vo2MaxDayToJson(Vo2MaxDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'value': instance.value,
  'unit': instance.unit,
  'sourceWorkoutIds': instance.sourceWorkoutIds,
  'band': instance.band?.toJson(),
  'reason': instance.reason,
};
