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

ActivityDetail _$ActivityDetailFromJson(Map<String, dynamic> json) =>
    ActivityDetail(
      kind: ActivityKind.fromWire(json['kind']),
      dayKey: json['dayKey'] as String,
      startedAt: const UtcDateTimeConverter().fromJson(
        json['startedAt'] as String,
      ),
      endedAt: const UtcDateTimeConverter().fromJson(json['endedAt'] as String),
      durationSec: (json['durationSec'] as num).toInt(),
      sportType: (json['sportType'] as num).toInt(),
      sportName: json['sportName'] as String? ?? '',
      hasDetail: json['hasDetail'] as bool? ?? false,
      id: json['id'] as String?,
      calories: (json['calories'] as num?)?.toInt(),
      avgHr: (json['avgHr'] as num?)?.toInt(),
      maxHr: (json['maxHr'] as num?)?.toInt(),
      minHr: (json['minHr'] as num?)?.toInt(),
      zones:
          (json['zones'] as List<dynamic>?)
              ?.map((e) => ActivityZone.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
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
      'calories': instance.calories,
      'avgHr': instance.avgHr,
      'maxHr': instance.maxHr,
      'minHr': instance.minHr,
      'zones': instance.zones.map((e) => e.toJson()).toList(),
    };

const _$ActivityKindEnumMap = {
  ActivityKind.workout: 'workout',
  ActivityKind.auto: 'auto',
};
