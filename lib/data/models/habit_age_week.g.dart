// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'habit_age_week.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HabitAgeWithheld _$HabitAgeWithheldFromJson(Map<String, dynamic> json) =>
    HabitAgeWithheld(
      reason: $enumDecode(
        _$HabitAgeWithheldReasonEnumMap,
        json['reason'],
        unknownValue: HabitAgeWithheldReason.unknown,
      ),
      have: (json['have'] as num?)?.toInt(),
      need: (json['need'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HabitAgeWithheldToJson(HabitAgeWithheld instance) =>
    <String, dynamic>{
      'reason': _$HabitAgeWithheldReasonEnumMap[instance.reason]!,
      'have': instance.have,
      'need': instance.need,
    };

const _$HabitAgeWithheldReasonEnumMap = {
  HabitAgeWithheldReason.needsBirthDate: 'needs_birth_date',
  HabitAgeWithheldReason.ageOutOfRange: 'age_out_of_range',
  HabitAgeWithheldReason.needsSex: 'needs_sex',
  HabitAgeWithheldReason.notApplicable: 'not_applicable',
  HabitAgeWithheldReason.preparing: 'preparing',
  HabitAgeWithheldReason.building: 'building',
  HabitAgeWithheldReason.notEnoughRestingHr: 'not_enough_resting_hr',
  HabitAgeWithheldReason.notEnoughSteps: 'not_enough_steps',
  HabitAgeWithheldReason.notEnoughRegularity: 'not_enough_regularity',
  HabitAgeWithheldReason.notEnoughSleep: 'not_enough_sleep',
  HabitAgeWithheldReason.unknown: 'unknown',
};

HabitAgeHabit _$HabitAgeHabitFromJson(Map<String, dynamic> json) =>
    HabitAgeHabit(
      key: json['key'] as String,
      label: json['label'] as String,
      typical: json['typical'] as String,
      effectYears: (json['effectYears'] as num?)?.toDouble(),
      input: json['input'] as String?,
      reason: json['reason'] as String?,
    );

Map<String, dynamic> _$HabitAgeHabitToJson(HabitAgeHabit instance) =>
    <String, dynamic>{
      'key': instance.key,
      'label': instance.label,
      'effectYears': instance.effectYears,
      'input': instance.input,
      'typical': instance.typical,
      'reason': instance.reason,
    };

HabitAgeCoverage _$HabitAgeCoverageFromJson(Map<String, dynamic> json) =>
    HabitAgeCoverage(
      spanDays: (json['spanDays'] as num).toInt(),
      restingHr: Coverage.fromJson(json['restingHr'] as Map<String, dynamic>),
      steps: Coverage.fromJson(json['steps'] as Map<String, dynamic>),
      regularity: Coverage.fromJson(json['regularity'] as Map<String, dynamic>),
      sleep: Coverage.fromJson(json['sleep'] as Map<String, dynamic>),
      vo2maxWorkouts: Coverage.fromJson(
        json['vo2maxWorkouts'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$HabitAgeCoverageToJson(HabitAgeCoverage instance) =>
    <String, dynamic>{
      'spanDays': instance.spanDays,
      'restingHr': instance.restingHr.toJson(),
      'steps': instance.steps.toJson(),
      'regularity': instance.regularity.toJson(),
      'sleep': instance.sleep.toJson(),
      'vo2maxWorkouts': instance.vo2maxWorkouts.toJson(),
    };

HabitAgeWeek _$HabitAgeWeekFromJson(Map<String, dynamic> json) => HabitAgeWeek(
  asOf: json['asOf'] as String,
  nextUpdate: json['nextUpdate'] as String,
  coverage: HabitAgeCoverage.fromJson(json['coverage'] as Map<String, dynamic>),
  chronologicalAge: (json['chronologicalAge'] as num?)?.toInt(),
  age: (json['age'] as num?)?.toInt(),
  low: (json['low'] as num?)?.toInt(),
  high: (json['high'] as num?)?.toInt(),
  offsetYears: (json['offsetYears'] as num?)?.toDouble(),
  early: json['early'] as bool? ?? false,
  capped: json['capped'] as bool? ?? false,
  changeFromLastWeek: (json['changeFromLastWeek'] as num?)?.toInt(),
  pace: (json['pace'] as num?)?.toDouble(),
  habits:
      (json['habits'] as List<dynamic>?)
          ?.map((e) => HabitAgeHabit.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  withheld: json['withheld'] == null
      ? null
      : HabitAgeWithheld.fromJson(json['withheld'] as Map<String, dynamic>),
);

Map<String, dynamic> _$HabitAgeWeekToJson(HabitAgeWeek instance) =>
    <String, dynamic>{
      'asOf': instance.asOf,
      'nextUpdate': instance.nextUpdate,
      'chronologicalAge': instance.chronologicalAge,
      'age': instance.age,
      'low': instance.low,
      'high': instance.high,
      'offsetYears': instance.offsetYears,
      'early': instance.early,
      'capped': instance.capped,
      'changeFromLastWeek': instance.changeFromLastWeek,
      'pace': instance.pace,
      'habits': instance.habits.map((e) => e.toJson()).toList(),
      'withheld': instance.withheld?.toJson(),
      'coverage': instance.coverage.toJson(),
    };
