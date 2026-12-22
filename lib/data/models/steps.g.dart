// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'steps.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StepsDayTotal _$StepsDayTotalFromJson(Map<String, dynamic> json) =>
    StepsDayTotal(
      dayKey: json['dayKey'] as String,
      steps: (json['steps'] as num).toInt(),
      classification: $enumDecodeNullable(
        _$StepsDayBandEnumMap,
        json['classification'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$StepsDayTotalToJson(StepsDayTotal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'steps': instance.steps,
      'classification': ?_$StepsDayBandEnumMap[instance.classification],
    };

const _$StepsDayBandEnumMap = {
  StepsDayBand.met: 'met',
  StepsDayBand.close: 'close',
  StepsDayBand.low: 'low',
};

StepsDay _$StepsDayFromJson(Map<String, dynamic> json) => StepsDay(
  dayKey: json['dayKey'] as String,
  hourly:
      (json['hourly'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const [],
  goal: (json['goal'] as num?)?.toInt(),
  goalMetAt: _$JsonConverterFromJson<String, DateTime>(
    json['goalMetAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  usualByNow: (json['usualByNow'] as num?)?.toInt(),
  totals30:
      (json['totals30'] as List<dynamic>?)
          ?.map((e) => StepsDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  asOfAt: _$JsonConverterFromJson<String, DateTime>(
    json['asOfAt'],
    const UtcDateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$StepsDayToJson(StepsDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'hourly': instance.hourly,
  'goal': instance.goal,
  'goalMetAt': _$JsonConverterToJson<String, DateTime>(
    instance.goalMetAt,
    const UtcDateTimeConverter().toJson,
  ),
  'usualByNow': instance.usualByNow,
  'totals30': instance.totals30.map((e) => e.toJson()).toList(),
  'asOfAt': _$JsonConverterToJson<String, DateTime>(
    instance.asOfAt,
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
