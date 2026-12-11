// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'energy.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EnergyPoint _$EnergyPointFromJson(Map<String, dynamic> json) => EnergyPoint(
  ts: const UtcDateTimeConverter().fromJson(json['ts'] as String),
  value: (json['value'] as num).toInt(),
);

Map<String, dynamic> _$EnergyPointToJson(EnergyPoint instance) =>
    <String, dynamic>{
      'ts': const UtcDateTimeConverter().toJson(instance.ts),
      'value': instance.value,
    };

EnergyDrainSplit _$EnergyDrainSplitFromJson(Map<String, dynamic> json) =>
    EnergyDrainSplit(
      movement: (json['movement'] as num?)?.toInt(),
      stress: (json['stress'] as num?)?.toInt(),
      awake: (json['awake'] as num?)?.toInt(),
    );

Map<String, dynamic> _$EnergyDrainSplitToJson(EnergyDrainSplit instance) =>
    <String, dynamic>{
      'movement': instance.movement,
      'stress': instance.stress,
      'awake': instance.awake,
    };

EnergyRechargeSplit _$EnergyRechargeSplitFromJson(Map<String, dynamic> json) =>
    EnergyRechargeSplit(
      sleep: (json['sleep'] as num?)?.toInt(),
      calmRest: (json['calmRest'] as num?)?.toInt(),
    );

Map<String, dynamic> _$EnergyRechargeSplitToJson(
  EnergyRechargeSplit instance,
) => <String, dynamic>{'sleep': instance.sleep, 'calmRest': instance.calmRest};

EnergyWorkoutProjection _$EnergyWorkoutProjectionFromJson(
  Map<String, dynamic> json,
) => EnergyWorkoutProjection(
  sportId: json['sportId'] as String,
  steps: (json['steps'] as num).toInt(),
  workoutsCounted: (json['workoutsCounted'] as num?)?.toInt(),
);

Map<String, dynamic> _$EnergyWorkoutProjectionToJson(
  EnergyWorkoutProjection instance,
) => <String, dynamic>{
  'sportId': instance.sportId,
  'steps': instance.steps,
  'workoutsCounted': instance.workoutsCounted,
};

EnergyWakingDay _$EnergyWakingDayFromJson(Map<String, dynamic> json) =>
    EnergyWakingDay(
      dayKey: json['dayKey'] as String,
      value: (json['value'] as num).toInt(),
      classification: $enumDecodeNullable(
        _$EnergyWakingBandEnumMap,
        json['classification'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$EnergyWakingDayToJson(EnergyWakingDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'value': instance.value,
      'classification': ?_$EnergyWakingBandEnumMap[instance.classification],
    };

const _$EnergyWakingBandEnumMap = {
  EnergyWakingBand.full: 'full',
  EnergyWakingBand.some: 'some',
  EnergyWakingBand.low: 'low',
};

EnergyDay _$EnergyDayFromJson(Map<String, dynamic> json) => EnergyDay(
  dayKey: json['dayKey'] as String,
  now: (json['now'] as num?)?.toInt(),
  recharged: (json['recharged'] as num?)?.toInt(),
  drained: (json['drained'] as num?)?.toInt(),
  series:
      (json['series'] as List<dynamic>?)
          ?.map((e) => EnergyPoint.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  drainSplit: json['drainSplit'] == null
      ? null
      : EnergyDrainSplit.fromJson(json['drainSplit'] as Map<String, dynamic>),
  rechargeSplit: json['rechargeSplit'] == null
      ? null
      : EnergyRechargeSplit.fromJson(
          json['rechargeSplit'] as Map<String, dynamic>,
        ),
  workoutProjection: json['workoutProjection'] == null
      ? null
      : EnergyWorkoutProjection.fromJson(
          json['workoutProjection'] as Map<String, dynamic>,
        ),
  waking30:
      (json['waking30'] as List<dynamic>?)
          ?.map((e) => EnergyWakingDay.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  firstNight: json['firstNight'] as bool? ?? false,
);

Map<String, dynamic> _$EnergyDayToJson(EnergyDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'now': instance.now,
  'recharged': instance.recharged,
  'drained': instance.drained,
  'series': instance.series.map((e) => e.toJson()).toList(),
  'drainSplit': instance.drainSplit?.toJson(),
  'rechargeSplit': instance.rechargeSplit?.toJson(),
  'workoutProjection': ?instance.workoutProjection?.toJson(),
  'waking30': instance.waking30.map((e) => e.toJson()).toList(),
  'firstNight': instance.firstNight,
};
