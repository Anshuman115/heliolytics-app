// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_metric.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityMetric _$ActivityMetricFromJson(Map<String, dynamic> json) =>
    ActivityMetric(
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
      steps: (json['steps'] as num?)?.toInt(),
      distanceM: (json['distanceM'] as num?)?.toDouble(),
      sets: (json['sets'] as num?)?.toInt(),
      sportId: json['sportId'] as String?,
      trainingLoad: (json['trainingLoad'] as num?)?.toDouble(),
      loadVsUsual: (json['loadVsUsual'] as num?)?.toDouble(),
      auto: json['auto'] as bool?,
    );

Map<String, dynamic> _$ActivityMetricToJson(ActivityMetric instance) =>
    <String, dynamic>{
      'kind': _$ActivityKindEnumMap[instance.kind]!,
      'dayKey': instance.dayKey,
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': const UtcDateTimeConverter().toJson(instance.endedAt),
      'durationSec': instance.durationSec,
      'sportType': instance.sportType,
      'sportName': instance.sportName,
      'hasDetail': instance.hasDetail,
      'id': ?instance.id,
      'calories': instance.calories,
      'avgHr': instance.avgHr,
      'maxHr': instance.maxHr,
      'minHr': instance.minHr,
      'steps': instance.steps,
      'distanceM': ?instance.distanceM,
      'sets': ?instance.sets,
      'sportId': ?instance.sportId,
      'trainingLoad': ?instance.trainingLoad,
      'loadVsUsual': ?instance.loadVsUsual,
      'auto': ?instance.auto,
    };

const _$ActivityKindEnumMap = {
  ActivityKind.workout: 'workout',
  ActivityKind.auto: 'auto',
};
