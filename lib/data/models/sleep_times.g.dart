// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_times.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SleepStageMinutes _$SleepStageMinutesFromJson(Map<String, dynamic> json) =>
    SleepStageMinutes(
      deep: (json['deep'] as num).toInt(),
      rem: (json['rem'] as num).toInt(),
      light: (json['light'] as num).toInt(),
      wake: (json['wake'] as num).toInt(),
    );

Map<String, dynamic> _$SleepStageMinutesToJson(SleepStageMinutes instance) =>
    <String, dynamic>{
      'deep': instance.deep,
      'rem': instance.rem,
      'light': instance.light,
      'wake': instance.wake,
    };

SleepTimes _$SleepTimesFromJson(Map<String, dynamic> json) => SleepTimes(
  id: json['id'] as String?,
  dayKey: json['dayKey'] as String?,
  nap: json['nap'] as bool? ?? false,
  start: _$JsonConverterFromJson<String, DateTime>(
    json['start'],
    const UtcDateTimeConverter().fromJson,
  ),
  end: _$JsonConverterFromJson<String, DateTime>(
    json['end'],
    const UtcDateTimeConverter().fromJson,
  ),
  originalStart: _$JsonConverterFromJson<String, DateTime>(
    json['originalStart'],
    const UtcDateTimeConverter().fromJson,
  ),
  originalEnd: _$JsonConverterFromJson<String, DateTime>(
    json['originalEnd'],
    const UtcDateTimeConverter().fromJson,
  ),
  edited: json['edited'] as bool? ?? false,
  score: (json['score'] as num?)?.toInt(),
  efficiencyPct: (json['efficiencyPct'] as num?)?.toInt(),
  stageMin: json['stageMin'] == null
      ? null
      : SleepStageMinutes.fromJson(json['stageMin'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SleepTimesToJson(SleepTimes instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'dayKey': ?instance.dayKey,
      'nap': instance.nap,
      'start': ?_$JsonConverterToJson<String, DateTime>(
        instance.start,
        const UtcDateTimeConverter().toJson,
      ),
      'end': ?_$JsonConverterToJson<String, DateTime>(
        instance.end,
        const UtcDateTimeConverter().toJson,
      ),
      'originalStart': ?_$JsonConverterToJson<String, DateTime>(
        instance.originalStart,
        const UtcDateTimeConverter().toJson,
      ),
      'originalEnd': ?_$JsonConverterToJson<String, DateTime>(
        instance.originalEnd,
        const UtcDateTimeConverter().toJson,
      ),
      'edited': instance.edited,
      'score': ?instance.score,
      'efficiencyPct': ?instance.efficiencyPct,
      'stageMin': ?instance.stageMin?.toJson(),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

SleepTimesUpdate _$SleepTimesUpdateFromJson(Map<String, dynamic> json) =>
    SleepTimesUpdate(
      start: const UtcDateTimeConverter().fromJson(json['start'] as String),
      end: const UtcDateTimeConverter().fromJson(json['end'] as String),
    );

Map<String, dynamic> _$SleepTimesUpdateToJson(SleepTimesUpdate instance) =>
    <String, dynamic>{
      'start': const UtcDateTimeConverter().toJson(instance.start),
      'end': const UtcDateTimeConverter().toJson(instance.end),
    };
