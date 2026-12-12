// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'floors_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FloorsHour _$FloorsHourFromJson(Map<String, dynamic> json) => FloorsHour(
  hour: (json['hour'] as num).toInt(),
  floors: (json['floors'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$FloorsHourToJson(FloorsHour instance) =>
    <String, dynamic>{'hour': instance.hour, 'floors': instance.floors};

FloorsDayTotal _$FloorsDayTotalFromJson(Map<String, dynamic> json) =>
    FloorsDayTotal(
      dayKey: json['dayKey'] as String,
      floors: (json['floors'] as num?)?.toInt(),
      classification: json['classification'] as String?,
    );

Map<String, dynamic> _$FloorsDayTotalToJson(FloorsDayTotal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'floors': instance.floors,
      'classification': instance.classification,
    };

FloorsDay _$FloorsDayFromJson(Map<String, dynamic> json) => FloorsDay(
  dayKey: json['dayKey'] as String,
  total: (json['total'] as num?)?.toInt(),
  goal: (json['goal'] as num?)?.toInt() ?? 10,
  goalMetAt: _$JsonConverterFromJson<String, DateTime>(
    json['goalMetAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  asOfAt: _$JsonConverterFromJson<String, DateTime>(
    json['asOfAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  hourly:
      (json['hourly'] as List<dynamic>?)
          ?.map((e) => FloorsHour.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  totals30:
      (json['totals30'] as List<dynamic>?)
          ?.map((e) => FloorsDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$FloorsDayToJson(FloorsDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'total': instance.total,
  'goal': instance.goal,
  'goalMetAt': _$JsonConverterToJson<String, DateTime>(
    instance.goalMetAt,
    const UtcDateTimeConverter().toJson,
  ),
  'asOfAt': _$JsonConverterToJson<String, DateTime>(
    instance.asOfAt,
    const UtcDateTimeConverter().toJson,
  ),
  'hourly': instance.hourly.map((e) => e.toJson()).toList(),
  'totals30': instance.totals30.map((e) => e.toJson()).toList(),
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
