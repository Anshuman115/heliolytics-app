// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recovery_time.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecoveryTime _$RecoveryTimeFromJson(Map<String, dynamic> json) => RecoveryTime(
  dayKey: json['dayKey'] as String,
  hoursLeft: (json['hoursLeft'] as num?)?.toInt(),
  readyAt: _$JsonConverterFromJson<String, DateTime>(
    json['readyAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  workoutId: json['workoutId'] as String?,
  recovered: json['recovered'] as bool?,
  windowHours: (json['windowHours'] as num?)?.toInt(),
);

Map<String, dynamic> _$RecoveryTimeToJson(RecoveryTime instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'hoursLeft': ?instance.hoursLeft,
      'readyAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.readyAt,
        const UtcDateTimeConverter().toJson,
      ),
      'workoutId': ?instance.workoutId,
      'windowHours': ?instance.windowHours,
      'recovered': ?instance.recovered,
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
