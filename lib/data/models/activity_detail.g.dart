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

ActivitySet _$ActivitySetFromJson(Map<String, dynamic> json) => ActivitySet(
  n: (json['n'] as num?)?.toInt(),
  reps: (json['reps'] as num?)?.toInt(),
  kg: (json['kg'] as num?)?.toDouble(),
  at: _$JsonConverterFromJson<String, DateTime>(
    json['at'],
    const UtcDateTimeConverter().fromJson,
  ),
  exercise: json['exercise'] as String?,
  done: json['done'] as bool?,
  restSec: (json['restSec'] as num?)?.toInt(),
);

Map<String, dynamic> _$ActivitySetToJson(ActivitySet instance) =>
    <String, dynamic>{
      'n': ?instance.n,
      'reps': ?instance.reps,
      'kg': ?instance.kg,
      'at': ?_$JsonConverterToJson<String, DateTime>(
        instance.at,
        const UtcDateTimeConverter().toJson,
      ),
      'exercise': ?instance.exercise,
      'done': ?instance.done,
      'restSec': ?instance.restSec,
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

ActivityRound _$ActivityRoundFromJson(Map<String, dynamic> json) =>
    ActivityRound(
      round: (json['round'] as num?)?.toInt(),
      bpm: (json['bpm'] as num?)?.toInt(),
      restDropBpm: (json['restDropBpm'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ActivityRoundToJson(ActivityRound instance) =>
    <String, dynamic>{
      'round': instance.round,
      'bpm': instance.bpm,
      'restDropBpm': ?instance.restDropBpm,
    };

ActivityCompare _$ActivityCompareFromJson(Map<String, dynamic> json) =>
    ActivityCompare(
      id: json['id'] as String?,
      distanceM: (json['distanceM'] as num?)?.toInt(),
      paceDeltaSec: (json['paceDeltaSec'] as num?)?.toInt(),
      label: json['label'] as String?,
      dayKey: json['dayKey'] as String?,
      avgHrDelta: (json['avgHrDelta'] as num?)?.toInt(),
      liftedKgDelta: (json['liftedKgDelta'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ActivityCompareToJson(ActivityCompare instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'distanceM': ?instance.distanceM,
      'paceDeltaSec': ?instance.paceDeltaSec,
      'label': ?instance.label,
      'dayKey': ?instance.dayKey,
      'avgHrDelta': ?instance.avgHrDelta,
      'liftedKgDelta': ?instance.liftedKgDelta,
    };

ActivityMindfulWeek _$ActivityMindfulWeekFromJson(Map<String, dynamic> json) =>
    ActivityMindfulWeek(
      done: (json['done'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ActivityMindfulWeekToJson(
  ActivityMindfulWeek instance,
) => <String, dynamic>{'done': ?instance.done, 'total': ?instance.total};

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
  sets: (json['sets'] as List<dynamic>?)
      ?.map((e) => ActivitySet.fromJson(e as Map<String, dynamic>))
      .toList(),
  rounds: (json['rounds'] as List<dynamic>?)
      ?.map((e) => ActivityRound.fromJson(e as Map<String, dynamic>))
      .toList(),
  source: json['source'] as String?,
  steps: (json['steps'] as num?)?.toInt(),
  loadUsual: (json['loadUsual'] as num?)?.toDouble(),
  hrDropBpm: (json['hrDropBpm'] as num?)?.toInt(),
  compareToLast: json['compareToLast'] == null
      ? null
      : ActivityCompare.fromJson(json['compareToLast'] as Map<String, dynamic>),
  vo2Max: (json['vo2Max'] as num?)?.toDouble(),
  elevationGainM: (json['elevationGainM'] as num?)?.toInt(),
  workSec: (json['workSec'] as num?)?.toInt(),
  restSec: (json['restSec'] as num?)?.toInt(),
  breathRpm: (json['breathRpm'] as num?)?.toDouble(),
  mindfulWeek: json['mindfulWeek'] == null
      ? null
      : ActivityMindfulWeek.fromJson(
          json['mindfulWeek'] as Map<String, dynamic>,
        ),
  avgRestSec: (json['avgRestSec'] as num?)?.toInt(),
  avgRestDropBpm: (json['avgRestDropBpm'] as num?)?.toInt(),
  trainingEffectLabel: json['trainingEffectLabel'] as String?,
  hrDropLabel: json['hrDropLabel'] as String?,
  intensityLabel: json['intensityLabel'] as String?,
  loadLabel: json['loadLabel'] as String?,
  caloriesEstimated: json['caloriesEstimated'] as bool?,
  weekSessions: (json['weekSessions'] as num?)?.toInt(),
  avgRestLabel: json['avgRestLabel'] as String?,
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
      'sets': instance.sets?.map((e) => e.toJson()).toList(),
      'rounds': instance.rounds?.map((e) => e.toJson()).toList(),
      'source': instance.source,
      'steps': ?instance.steps,
      'loadUsual': ?instance.loadUsual,
      'hrDropBpm': ?instance.hrDropBpm,
      'compareToLast': ?instance.compareToLast?.toJson(),
      'vo2Max': ?instance.vo2Max,
      'elevationGainM': ?instance.elevationGainM,
      'workSec': ?instance.workSec,
      'restSec': ?instance.restSec,
      'breathRpm': ?instance.breathRpm,
      'mindfulWeek': ?instance.mindfulWeek?.toJson(),
      'avgRestSec': ?instance.avgRestSec,
      'avgRestDropBpm': ?instance.avgRestDropBpm,
      'trainingEffectLabel': ?instance.trainingEffectLabel,
      'hrDropLabel': ?instance.hrDropLabel,
      'intensityLabel': ?instance.intensityLabel,
      'loadLabel': ?instance.loadLabel,
      'caloriesEstimated': ?instance.caloriesEstimated,
      'weekSessions': ?instance.weekSessions,
      'avgRestLabel': ?instance.avgRestLabel,
    };

const _$ActivityKindEnumMap = {
  ActivityKind.workout: 'workout',
  ActivityKind.auto: 'auto',
};
