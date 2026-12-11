// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'night_vitals.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NightVitalsPoint _$NightVitalsPointFromJson(Map<String, dynamic> json) =>
    NightVitalsPoint(
      ts: const UtcDateTimeConverter().fromJson(json['ts'] as String),
      value: (json['value'] as num).toDouble(),
    );

Map<String, dynamic> _$NightVitalsPointToJson(NightVitalsPoint instance) =>
    <String, dynamic>{
      'ts': const UtcDateTimeConverter().toJson(instance.ts),
      'value': instance.value,
    };

NightVitals _$NightVitalsFromJson(Map<String, dynamic> json) => NightVitals(
  dayKey: json['dayKey'] as String,
  sleepStart: _$JsonConverterFromJson<String, DateTime>(
    json['sleepStart'],
    const UtcDateTimeConverter().fromJson,
  ),
  sleepEnd: _$JsonConverterFromJson<String, DateTime>(
    json['sleepEnd'],
    const UtcDateTimeConverter().fromJson,
  ),
  hrMin: (json['hrMin'] as num?)?.toInt(),
  hrMinAt: _$JsonConverterFromJson<String, DateTime>(
    json['hrMinAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  hrAvgAsleep: (json['hrAvgAsleep'] as num?)?.toInt(),
  hrv: (json['hrv'] as num?)?.toDouble(),
  hrSeries:
      (json['hrSeries'] as List<dynamic>?)
          ?.map((e) => NightVitalsPoint.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  breathSeries:
      (json['breathSeries'] as List<dynamic>?)
          ?.map((e) => NightVitalsPoint.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$NightVitalsToJson(NightVitals instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'sleepStart': ?_$JsonConverterToJson<String, DateTime>(
        instance.sleepStart,
        const UtcDateTimeConverter().toJson,
      ),
      'sleepEnd': ?_$JsonConverterToJson<String, DateTime>(
        instance.sleepEnd,
        const UtcDateTimeConverter().toJson,
      ),
      'hrMin': ?instance.hrMin,
      'hrMinAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.hrMinAt,
        const UtcDateTimeConverter().toJson,
      ),
      'hrAvgAsleep': ?instance.hrAvgAsleep,
      'hrv': ?instance.hrv,
      'hrSeries': instance.hrSeries.map((e) => e.toJson()).toList(),
      'breathSeries': instance.breathSeries.map((e) => e.toJson()).toList(),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
