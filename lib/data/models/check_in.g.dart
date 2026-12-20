// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'check_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CheckIn _$CheckInFromJson(Map<String, dynamic> json) => CheckIn(
  dayKey: json['dayKey'] as String,
  score: (json['score'] as num?)?.toInt(),
  answeredAt: _$JsonConverterFromJson<String, DateTime>(
    json['answeredAt'],
    const UtcDateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$CheckInToJson(CheckIn instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'score': ?instance.score,
  'answeredAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.answeredAt,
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
