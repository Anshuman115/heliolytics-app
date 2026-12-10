// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'heart_rate_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HrLatest _$HrLatestFromJson(Map<String, dynamic> json) => HrLatest(
  bpm: (json['bpm'] as num?)?.toInt(),
  sampledAt: _$JsonConverterFromJson<String, DateTime>(
    json['sampledAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  source: json['source'] as String?,
);

Map<String, dynamic> _$HrLatestToJson(HrLatest instance) => <String, dynamic>{
  'bpm': instance.bpm,
  'sampledAt': _$JsonConverterToJson<String, DateTime>(
    instance.sampledAt,
    const UtcDateTimeConverter().toJson,
  ),
  'source': instance.source,
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

HrMinuteSummary _$HrMinuteSummaryFromJson(Map<String, dynamic> json) =>
    HrMinuteSummary(
      avgBpm: (json['avgBpm'] as num?)?.toInt(),
      minBpm: (json['minBpm'] as num?)?.toInt(),
      maxBpm: (json['maxBpm'] as num?)?.toInt(),
      pointCount: (json['pointCount'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HrMinuteSummaryToJson(HrMinuteSummary instance) =>
    <String, dynamic>{
      'avgBpm': instance.avgBpm,
      'minBpm': instance.minBpm,
      'maxBpm': instance.maxBpm,
      'pointCount': instance.pointCount,
    };
