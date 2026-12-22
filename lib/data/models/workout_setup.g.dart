// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_setup.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutSetup _$WorkoutSetupFromJson(Map<String, dynamic> json) => WorkoutSetup(
  goal:
      $enumDecodeNullable(_$DistanceGoalEnumMap, json['goal']) ??
      DistanceGoal.none,
  distanceM: (json['distanceM'] as num?)?.toInt(),
  timeSec: (json['timeSec'] as num?)?.toInt(),
  zoneLow: (json['zoneLow'] as num?)?.toInt(),
  zoneHigh: (json['zoneHigh'] as num?)?.toInt(),
  intervalReps: (json['intervalReps'] as num?)?.toInt(),
  intervalRepDistanceM: (json['intervalRepDistanceM'] as num?)?.toInt(),
  intervalRepSec: (json['intervalRepSec'] as num?)?.toInt(),
  intervalRestSec: (json['intervalRestSec'] as num?)?.toInt(),
  strengthMode:
      $enumDecodeNullable(_$StrengthModeEnumMap, json['strengthMode']) ??
      StrengthMode.open,
  strengthSets: (json['strengthSets'] as num?)?.toInt(),
  strengthRestSec: (json['strengthRestSec'] as num?)?.toInt(),
  trackSets: json['trackSets'] as bool? ?? false,
  logReps: json['logReps'] as bool? ?? false,
  endRestEarly: json['endRestEarly'] as bool? ?? false,
  hiitMode:
      $enumDecodeNullable(_$HiitModeEnumMap, json['hiitMode']) ?? HiitMode.free,
  hiitRounds: (json['hiitRounds'] as num?)?.toInt(),
  hiitWorkSec: (json['hiitWorkSec'] as num?)?.toInt(),
  hiitRestSec: (json['hiitRestSec'] as num?)?.toInt(),
  hiitPreset: $enumDecodeNullable(_$HiitPresetEnumMap, json['hiitPreset']),
  warmUp: json['warmUp'] as bool? ?? false,
  gameMode:
      $enumDecodeNullable(_$GameModeEnumMap, json['gameMode']) ?? GameMode.free,
  gameSplit: $enumDecodeNullable(_$PeriodSplitEnumMap, json['gameSplit']),
  periodMin: (json['periodMin'] as num?)?.toInt(),
  breakMin: (json['breakMin'] as num?)?.toInt(),
  mindMode:
      $enumDecodeNullable(_$MindBodyModeEnumMap, json['mindMode']) ??
      MindBodyMode.open,
  mindTimeSec: (json['mindTimeSec'] as num?)?.toInt(),
  quietStrap: json['quietStrap'] as bool? ?? false,
  outdoor: json['outdoor'] as bool? ?? false,
  askToEnd: json['askToEnd'] as bool? ?? false,
);

Map<String, dynamic> _$WorkoutSetupToJson(WorkoutSetup instance) =>
    <String, dynamic>{
      'goal': _$DistanceGoalEnumMap[instance.goal]!,
      'distanceM': instance.distanceM,
      'timeSec': instance.timeSec,
      'zoneLow': instance.zoneLow,
      'zoneHigh': instance.zoneHigh,
      'intervalReps': instance.intervalReps,
      'intervalRepDistanceM': instance.intervalRepDistanceM,
      'intervalRepSec': instance.intervalRepSec,
      'intervalRestSec': instance.intervalRestSec,
      'strengthMode': _$StrengthModeEnumMap[instance.strengthMode]!,
      'strengthSets': instance.strengthSets,
      'strengthRestSec': instance.strengthRestSec,
      'trackSets': instance.trackSets,
      'logReps': instance.logReps,
      'endRestEarly': instance.endRestEarly,
      'hiitMode': _$HiitModeEnumMap[instance.hiitMode]!,
      'hiitRounds': instance.hiitRounds,
      'hiitWorkSec': instance.hiitWorkSec,
      'hiitRestSec': instance.hiitRestSec,
      'hiitPreset': _$HiitPresetEnumMap[instance.hiitPreset],
      'warmUp': instance.warmUp,
      'gameMode': _$GameModeEnumMap[instance.gameMode]!,
      'gameSplit': _$PeriodSplitEnumMap[instance.gameSplit],
      'periodMin': instance.periodMin,
      'breakMin': instance.breakMin,
      'mindMode': _$MindBodyModeEnumMap[instance.mindMode]!,
      'mindTimeSec': instance.mindTimeSec,
      'quietStrap': instance.quietStrap,
      'outdoor': instance.outdoor,
      'askToEnd': instance.askToEnd,
    };

const _$DistanceGoalEnumMap = {
  DistanceGoal.none: 'none',
  DistanceGoal.distance: 'distance',
  DistanceGoal.time: 'time',
  DistanceGoal.zone: 'zone',
  DistanceGoal.intervals: 'intervals',
};

const _$StrengthModeEnumMap = {
  StrengthMode.open: 'open',
  StrengthMode.plan: 'plan',
};

const _$HiitModeEnumMap = {
  HiitMode.free: 'free',
  HiitMode.timed: 'timed',
  HiitMode.everyMinute: 'everyMinute',
};

const _$HiitPresetEnumMap = {
  HiitPreset.tabata: 'tabata',
  HiitPreset.fortyTwenty: 'fortyTwenty',
  HiitPreset.custom: 'custom',
};

const _$GameModeEnumMap = {GameMode.free: 'free', GameMode.periods: 'periods'};

const _$PeriodSplitEnumMap = {
  PeriodSplit.halves: 'halves',
  PeriodSplit.quarters: 'quarters',
  PeriodSplit.periods: 'periods',
};

const _$MindBodyModeEnumMap = {
  MindBodyMode.open: 'open',
  MindBodyMode.time: 'time',
};
