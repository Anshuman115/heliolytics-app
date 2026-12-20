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

Vo2MaxScale _$Vo2MaxScaleFromJson(Map<String, dynamic> json) => Vo2MaxScale(
  caption: json['caption'] as String?,
  bands:
      (json['bands'] as List<dynamic>?)
          ?.map((e) => Vo2MaxBand.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$Vo2MaxScaleToJson(Vo2MaxScale instance) =>
    <String, dynamic>{
      'caption': instance.caption,
      'bands': instance.bands.map((e) => e.toJson()).toList(),
    };

Vo2MaxSource _$Vo2MaxSourceFromJson(Map<String, dynamic> json) => Vo2MaxSource(
  dayKey: json['dayKey'] as String,
  value: (json['value'] as num?)?.toDouble(),
  sportName: json['sportName'] as String?,
);

Map<String, dynamic> _$Vo2MaxSourceToJson(Vo2MaxSource instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'value': instance.value,
      'sportName': instance.sportName,
    };

Vo2MaxDayTotal _$Vo2MaxDayTotalFromJson(Map<String, dynamic> json) =>
    Vo2MaxDayTotal(
      dayKey: json['dayKey'] as String,
      value: (json['value'] as num?)?.toDouble(),
      classification: $enumDecodeNullable(
        _$Vo2MaxDayWeightEnumMap,
        json['classification'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$Vo2MaxDayTotalToJson(Vo2MaxDayTotal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'value': instance.value,
      'classification': ?_$Vo2MaxDayWeightEnumMap[instance.classification],
    };

const _$Vo2MaxDayWeightEnumMap = {
  Vo2MaxDayWeight.newEstimate: 'new',
  Vo2MaxDayWeight.carried: 'carried',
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
  scale: json['scale'] == null
      ? null
      : Vo2MaxScale.fromJson(json['scale'] as Map<String, dynamic>),
  fitnessAgeYears: (json['fitnessAgeYears'] as num?)?.toInt(),
  reason: json['reason'] as String?,
  sources:
      (json['sources'] as List<dynamic>?)
          ?.map((e) => Vo2MaxSource.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  totals30:
      (json['totals30'] as List<dynamic>?)
          ?.map((e) => Vo2MaxDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$Vo2MaxDayToJson(Vo2MaxDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'value': instance.value,
  'unit': instance.unit,
  'sourceWorkoutIds': instance.sourceWorkoutIds,
  'band': instance.band?.toJson(),
  'scale': ?instance.scale?.toJson(),
  'fitnessAgeYears': ?instance.fitnessAgeYears,
  'reason': instance.reason,
  'sources': instance.sources.map((e) => e.toJson()).toList(),
  'totals30': instance.totals30.map((e) => e.toJson()).toList(),
};
