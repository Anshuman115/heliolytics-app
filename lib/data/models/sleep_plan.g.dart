// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_plan.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SleepPlanNights _$SleepPlanNightsFromJson(Map<String, dynamic> json) =>
    SleepPlanNights(
      n: (json['n'] as num).toInt(),
      of: (json['of'] as num).toInt(),
    );

Map<String, dynamic> _$SleepPlanNightsToJson(SleepPlanNights instance) =>
    <String, dynamic>{'n': instance.n, 'of': instance.of};

SleepPlanNight _$SleepPlanNightFromJson(Map<String, dynamic> json) =>
    SleepPlanNight(
      dayKey: json['dayKey'] as String,
      result: json['result'] as String,
    );

Map<String, dynamic> _$SleepPlanNightToJson(SleepPlanNight instance) =>
    <String, dynamic>{'dayKey': instance.dayKey, 'result': instance.result};

SleepPlan _$SleepPlanFromJson(Map<String, dynamic> json) => SleepPlan(
  sleepNeedMin: (json['sleepNeedMin'] as num?)?.toInt(),
  targetMin: (json['targetMin'] as num?)?.toInt(),
  targetSource: $enumDecodeNullable(
    _$SleepTargetSourceEnumMap,
    json['targetSource'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  wakeWeekday: json['wakeWeekday'] as String?,
  wakeWeekend: json['wakeWeekend'] as String?,
  daysMask: json['daysMask'] as String?,
  windDownLeadMin: (json['windDownLeadMin'] as num?)?.toInt(),
  bedtime: json['bedtime'] as String?,
  nightsWorn: json['nightsWorn'] == null
      ? null
      : SleepPlanNights.fromJson(json['nightsWorn'] as Map<String, dynamic>),
  nights: (json['nights'] as List<dynamic>?)
      ?.map((e) => SleepPlanNight.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$SleepPlanToJson(SleepPlan instance) => <String, dynamic>{
  'sleepNeedMin': ?instance.sleepNeedMin,
  'targetMin': ?instance.targetMin,
  'targetSource': ?_$SleepTargetSourceEnumMap[instance.targetSource],
  'wakeWeekday': ?instance.wakeWeekday,
  'wakeWeekend': ?instance.wakeWeekend,
  'daysMask': ?instance.daysMask,
  'windDownLeadMin': ?instance.windDownLeadMin,
  'bedtime': ?instance.bedtime,
  'nightsWorn': ?instance.nightsWorn?.toJson(),
  'nights': ?instance.nights?.map((e) => e.toJson()).toList(),
};

const _$SleepTargetSourceEnumMap = {
  SleepTargetSource.goal: 'goal',
  SleepTargetSource.need: 'need',
};

SleepPlanUpdate _$SleepPlanUpdateFromJson(Map<String, dynamic> json) =>
    SleepPlanUpdate(
      wakeWeekday: json['wakeWeekday'] as String,
      wakeWeekend: json['wakeWeekend'] as String,
      daysMask: json['daysMask'] as String,
      windDownLeadMin: (json['windDownLeadMin'] as num?)?.toInt(),
    );

Map<String, dynamic> _$SleepPlanUpdateToJson(SleepPlanUpdate instance) =>
    <String, dynamic>{
      'wakeWeekday': instance.wakeWeekday,
      'wakeWeekend': instance.wakeWeekend,
      'daysMask': instance.daysMask,
      'windDownLeadMin': ?instance.windDownLeadMin,
    };
