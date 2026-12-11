// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'habit_age_week.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HabitAgeHabit _$HabitAgeHabitFromJson(Map<String, dynamic> json) =>
    HabitAgeHabit(
      key: json['key'] as String,
      label: json['label'] as String,
      effectYears: (json['effectYears'] as num?)?.toDouble(),
      input: json['input'] as String?,
      reason: json['reason'] as String?,
    );

Map<String, dynamic> _$HabitAgeHabitToJson(HabitAgeHabit instance) =>
    <String, dynamic>{
      'key': instance.key,
      'label': instance.label,
      'effectYears': ?instance.effectYears,
      'input': ?instance.input,
      'reason': ?instance.reason,
    };

HabitAgeCoverage _$HabitAgeCoverageFromJson(Map<String, dynamic> json) =>
    HabitAgeCoverage(
      n: (json['n'] as num).toInt(),
      of: (json['of'] as num).toInt(),
    );

Map<String, dynamic> _$HabitAgeCoverageToJson(HabitAgeCoverage instance) =>
    <String, dynamic>{'n': instance.n, 'of': instance.of};

HabitAgeWeek _$HabitAgeWeekFromJson(Map<String, dynamic> json) => HabitAgeWeek(
  weekStart: json['weekStart'] as String,
  age: (json['age'] as num?)?.toDouble(),
  low: (json['low'] as num?)?.toDouble(),
  high: (json['high'] as num?)?.toDouble(),
  pace: (json['pace'] as num?)?.toDouble(),
  habits:
      (json['habits'] as List<dynamic>?)
          ?.map((e) => HabitAgeHabit.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  withheld: json['withheld'] as String?,
  nextUpdate: json['nextUpdate'] as String?,
  wornDays: json['wornDays'] == null
      ? null
      : HabitAgeCoverage.fromJson(json['wornDays'] as Map<String, dynamic>),
  fullDays: json['fullDays'] == null
      ? null
      : HabitAgeCoverage.fromJson(json['fullDays'] as Map<String, dynamic>),
  sleepNights: json['sleepNights'] == null
      ? null
      : HabitAgeCoverage.fromJson(json['sleepNights'] as Map<String, dynamic>),
);

Map<String, dynamic> _$HabitAgeWeekToJson(HabitAgeWeek instance) =>
    <String, dynamic>{
      'weekStart': instance.weekStart,
      'age': ?instance.age,
      'low': ?instance.low,
      'high': ?instance.high,
      'pace': ?instance.pace,
      'habits': instance.habits.map((e) => e.toJson()).toList(),
      'withheld': instance.withheld,
      'nextUpdate': ?instance.nextUpdate,
      'wornDays': ?instance.wornDays?.toJson(),
      'fullDays': ?instance.fullDays?.toJson(),
      'sleepNights': ?instance.sleepNights?.toJson(),
    };
