// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_detail.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityZone _$ActivityZoneFromJson(Map<String, dynamic> json) => ActivityZone(
  zone: (json['zone'] as num).toInt(),
  sec: (json['sec'] as num).toInt(),
);

Map<String, dynamic> _$ActivityZoneToJson(ActivityZone instance) =>
    <String, dynamic>{'zone': instance.zone, 'sec': instance.sec};

ActivitySplit _$ActivitySplitFromJson(Map<String, dynamic> json) =>
    ActivitySplit(
      km: (json['km'] as num).toInt(),
      sec: (json['sec'] as num).toInt(),
      zone: (json['zone'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ActivitySplitToJson(ActivitySplit instance) =>
    <String, dynamic>{
      'km': instance.km,
      'sec': instance.sec,
      'zone': ?instance.zone,
    };

ActivityCompare _$ActivityCompareFromJson(Map<String, dynamic> json) =>
    ActivityCompare(
      id: json['id'] as String?,
      distanceM: (json['distanceM'] as num?)?.toInt(),
      paceDeltaSec: (json['paceDeltaSec'] as num?)?.toInt(),
      dayKey: json['dayKey'] as String?,
      avgHrDelta: (json['avgHrDelta'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ActivityCompareToJson(ActivityCompare instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'distanceM': ?instance.distanceM,
      'paceDeltaSec': ?instance.paceDeltaSec,
      'dayKey': ?instance.dayKey,
      'avgHrDelta': ?instance.avgHrDelta,
    };

ActivityDetail _$ActivityDetailFromJson(
  Map<String, dynamic> json,
) => ActivityDetail(
  kind: ActivityKind.fromWire(json['kind']),
  dayKey: json['dayKey'] as String,
  startedAt: const UtcDateTimeConverter().fromJson(json['startedAt'] as String),
  endedAt: const UtcDateTimeConverter().fromJson(json['endedAt'] as String),
  durationSec: (json['durationSec'] as num).toInt(),
  sportType: (json['sportType'] as num).toInt(),
  sportName: json['sportName'] as String? ?? '',
  hasDetail: json['hasDetail'] as bool? ?? false,
  id: json['id'] as String?,
  sportId: json['sportId'] as String?,
  originalStart: _$JsonConverterFromJson<String, DateTime>(
    json['originalStart'],
    const UtcDateTimeConverter().fromJson,
  ),
  originalEnd: _$JsonConverterFromJson<String, DateTime>(
    json['originalEnd'],
    const UtcDateTimeConverter().fromJson,
  ),
  distanceM: (json['distanceM'] as num?)?.toInt(),
  calories: (json['calories'] as num?)?.toInt(),
  avgHr: (json['avgHr'] as num?)?.toInt(),
  maxHr: (json['maxHr'] as num?)?.toInt(),
  minHr: (json['minHr'] as num?)?.toInt(),
  trainingLoad: (json['trainingLoad'] as num?)?.toDouble(),
  trainingEffect: (json['trainingEffect'] as num?)?.toDouble(),
  recoveryHours: (json['recoveryHours'] as num?)?.toInt(),
  zones:
      (json['zones'] as List<dynamic>?)
          ?.map((e) => ActivityZone.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  splits: (json['splits'] as List<dynamic>?)
      ?.map((e) => ActivitySplit.fromJson(e as Map<String, dynamic>))
      .toList(),
  source: json['source'] as String?,
  steps: (json['steps'] as num?)?.toInt(),
  loadUsual: (json['loadUsual'] as num?)?.toDouble(),
  hrDropBpm: (json['hrDropBpm'] as num?)?.toInt(),
  compareToLast: json['compareToLast'] == null
      ? null
      : ActivityCompare.fromJson(json['compareToLast'] as Map<String, dynamic>),
  caloriesEstimated: json['caloriesEstimated'] as bool?,
);

Map<String, dynamic> _$ActivityDetailToJson(ActivityDetail instance) =>
    <String, dynamic>{
      'id': instance.id,
      'kind': _$ActivityKindEnumMap[instance.kind]!,
      'dayKey': instance.dayKey,
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': const UtcDateTimeConverter().toJson(instance.endedAt),
      'durationSec': instance.durationSec,
      'sportType': instance.sportType,
      'sportName': instance.sportName,
      'hasDetail': instance.hasDetail,
      'sportId': ?instance.sportId,
      'originalStart': ?_$JsonConverterToJson<String, DateTime>(
        instance.originalStart,
        const UtcDateTimeConverter().toJson,
      ),
      'originalEnd': ?_$JsonConverterToJson<String, DateTime>(
        instance.originalEnd,
        const UtcDateTimeConverter().toJson,
      ),
      'distanceM': instance.distanceM,
      'calories': instance.calories,
      'avgHr': instance.avgHr,
      'maxHr': instance.maxHr,
      'minHr': instance.minHr,
      'trainingLoad': ?instance.trainingLoad,
      'trainingEffect': instance.trainingEffect,
      'recoveryHours': instance.recoveryHours,
      'zones': instance.zones.map((e) => e.toJson()).toList(),
      'splits': instance.splits?.map((e) => e.toJson()).toList(),
      'source': instance.source,
      'steps': ?instance.steps,
      'loadUsual': ?instance.loadUsual,
      'hrDropBpm': ?instance.hrDropBpm,
      'compareToLast': ?instance.compareToLast?.toJson(),
      'caloriesEstimated': ?instance.caloriesEstimated,
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

const _$ActivityKindEnumMap = {
  ActivityKind.workout: 'workout',
  ActivityKind.auto: 'auto',
};

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
