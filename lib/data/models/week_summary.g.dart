// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'week_summary.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WeekSummaryDay _$WeekSummaryDayFromJson(Map<String, dynamic> json) =>
    WeekSummaryDay(
      dayKey: json['dayKey'] as String,
      recorded: json['recorded'] as bool,
      steps: (json['steps'] as num?)?.toInt(),
      goalMet: json['goalMet'] as bool?,
      activeMin: (json['activeMin'] as num?)?.toInt(),
      workouts: (json['workouts'] as num?)?.toInt(),
      asleepAfter: json['asleepAfter'] as String?,
    );

Map<String, dynamic> _$WeekSummaryDayToJson(WeekSummaryDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'recorded': instance.recorded,
      'steps': instance.steps,
      'goalMet': instance.goalMet,
      'activeMin': instance.activeMin,
      'workouts': instance.workouts,
      'asleepAfter': instance.asleepAfter,
    };

WeekSummaryLastWeek _$WeekSummaryLastWeekFromJson(Map<String, dynamic> json) =>
    WeekSummaryLastWeek(
      steps: (json['steps'] as num?)?.toInt(),
      activeMin: (json['activeMin'] as num?)?.toInt(),
      workouts: (json['workouts'] as num?)?.toInt(),
    );

Map<String, dynamic> _$WeekSummaryLastWeekToJson(
  WeekSummaryLastWeek instance,
) => <String, dynamic>{
  'steps': instance.steps,
  'activeMin': instance.activeMin,
  'workouts': instance.workouts,
};

WeekSummary _$WeekSummaryFromJson(Map<String, dynamic> json) => WeekSummary(
  weekStart: json['weekStart'] as String,
  days:
      (json['days'] as List<dynamic>?)
          ?.map((e) => WeekSummaryDay.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  lastWeek: json['lastWeek'] == null
      ? null
      : WeekSummaryLastWeek.fromJson(json['lastWeek'] as Map<String, dynamic>),
  busiestDay: json['busiestDay'] as String?,
);

Map<String, dynamic> _$WeekSummaryToJson(WeekSummary instance) =>
    <String, dynamic>{
      'weekStart': instance.weekStart,
      'days': instance.days.map((e) => e.toJson()).toList(),
      'lastWeek': ?instance.lastWeek?.toJson(),
      'busiestDay': instance.busiestDay,
    };
