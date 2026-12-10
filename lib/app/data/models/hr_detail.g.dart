// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hr_detail.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HrReading _$HrReadingFromJson(Map<String, dynamic> json) => HrReading(
  bpm: (json['bpm'] as num?)?.toInt(),
  sampledAt: _$JsonConverterFromJson<String, DateTime>(
    json['sampledAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  source: json['source'] as String?,
);

Map<String, dynamic> _$HrReadingToJson(HrReading instance) => <String, dynamic>{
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

HrPoint _$HrPointFromJson(Map<String, dynamic> json) => HrPoint(
  bpm: (json['bpm'] as num).toInt(),
  sampledAt: const UtcDateTimeConverter().fromJson(json['sampledAt'] as String),
  source: json['source'] as String?,
);

Map<String, dynamic> _$HrPointToJson(HrPoint instance) => <String, dynamic>{
  'bpm': instance.bpm,
  'sampledAt': const UtcDateTimeConverter().toJson(instance.sampledAt),
  'source': instance.source,
};

HrSecondBySecond _$HrSecondBySecondFromJson(Map<String, dynamic> json) {
  $checkKeys(json, requiredKeys: const ['points']);
  return HrSecondBySecond(
    from: const UtcDateTimeConverter().fromJson(json['from'] as String),
    to: const UtcDateTimeConverter().fromJson(json['to'] as String),
    maxBpm: (json['maxBpm'] as num?)?.toInt(),
    minBpm: (json['minBpm'] as num?)?.toInt(),
    points:
        (json['points'] as List<dynamic>?)
            ?.map((e) => HrPoint.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$HrSecondBySecondToJson(HrSecondBySecond instance) =>
    <String, dynamic>{
      'from': const UtcDateTimeConverter().toJson(instance.from),
      'to': const UtcDateTimeConverter().toJson(instance.to),
      'maxBpm': instance.maxBpm,
      'minBpm': instance.minBpm,
      'points': instance.points.map((e) => e.toJson()).toList(),
    };

SpotReading _$SpotReadingFromJson(Map<String, dynamic> json) => SpotReading(
  kind: $enumDecodeNullable(
    _$SpotReadingKindEnumMap,
    json['kind'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  sampledAt: const UtcDateTimeConverter().fromJson(json['sampledAt'] as String),
  value: (json['value'] as num).toDouble(),
  unit: json['unit'] as String?,
  source: json['source'] as String?,
);

Map<String, dynamic> _$SpotReadingToJson(SpotReading instance) =>
    <String, dynamic>{
      'kind': _$SpotReadingKindEnumMap[instance.kind],
      'sampledAt': const UtcDateTimeConverter().toJson(instance.sampledAt),
      'value': instance.value,
      'unit': instance.unit,
      'source': instance.source,
    };

const _$SpotReadingKindEnumMap = {
  SpotReadingKind.heartRate: 'heartRate',
  SpotReadingKind.stress: 'stress',
};

HrDetail _$HrDetailFromJson(Map<String, dynamic> json) {
  $checkKeys(json, requiredKeys: const ['days']);
  return HrDetail(
    days:
        (json['days'] as List<dynamic>?)
            ?.map(
              (e) => CompactSeriesPacket.fromJson(e as Map<String, dynamic>),
            )
            .toList() ??
        const [],
    latest: json['latest'] == null
        ? null
        : HrReading.fromJson(json['latest'] as Map<String, dynamic>),
    minuteSummary: json['minuteSummary'] == null
        ? null
        : HrMinuteSummary.fromJson(
            json['minuteSummary'] as Map<String, dynamic>,
          ),
    secondBySecond: json['secondBySecond'] == null
        ? null
        : HrSecondBySecond.fromJson(
            json['secondBySecond'] as Map<String, dynamic>,
          ),
    spotReadings: (json['spotReadings'] as List<dynamic>?)
        ?.map((e) => SpotReading.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

Map<String, dynamic> _$HrDetailToJson(HrDetail instance) => <String, dynamic>{
  'days': instance.days.map((e) => e.toJson()).toList(),
  'latest': instance.latest?.toJson(),
  'minuteSummary': instance.minuteSummary?.toJson(),
  'secondBySecond': instance.secondBySecond?.toJson(),
  'spotReadings': instance.spotReadings?.map((e) => e.toJson()).toList(),
};
