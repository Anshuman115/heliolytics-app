// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'goals.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GoalLimit _$GoalLimitFromJson(Map<String, dynamic> json) => GoalLimit(
  min: (json['min'] as num).toInt(),
  max: (json['max'] as num).toInt(),
  step: (json['step'] as num).toInt(),
);

Map<String, dynamic> _$GoalLimitToJson(GoalLimit instance) => <String, dynamic>{
  'min': instance.min,
  'max': instance.max,
  'step': instance.step,
};

GoalLimits _$GoalLimitsFromJson(Map<String, dynamic> json) => GoalLimits(
  steps: GoalLimit.fromJson(json['steps'] as Map<String, dynamic>),
  sleepMin: GoalLimit.fromJson(json['sleepMin'] as Map<String, dynamic>),
  activeHours: GoalLimit.fromJson(json['activeHours'] as Map<String, dynamic>),
  workoutsPerWeek: GoalLimit.fromJson(
    json['workoutsPerWeek'] as Map<String, dynamic>,
  ),
  activeKcal: GoalLimit.fromJson(json['activeKcal'] as Map<String, dynamic>),
);

Map<String, dynamic> _$GoalLimitsToJson(GoalLimits instance) =>
    <String, dynamic>{
      'steps': instance.steps.toJson(),
      'sleepMin': instance.sleepMin.toJson(),
      'activeHours': instance.activeHours.toJson(),
      'workoutsPerWeek': instance.workoutsPerWeek.toJson(),
      'activeKcal': instance.activeKcal.toJson(),
    };

GoalSuggestions _$GoalSuggestionsFromJson(Map<String, dynamic> json) =>
    GoalSuggestions(
      steps: (json['steps'] as num?)?.toInt(),
      sleepMin: (json['sleepMin'] as num?)?.toInt(),
      activeHours: (json['activeHours'] as num?)?.toInt(),
      workoutsPerWeek: (json['workoutsPerWeek'] as num?)?.toInt(),
      activeKcal: (json['activeKcal'] as num?)?.toInt(),
    );

Map<String, dynamic> _$GoalSuggestionsToJson(GoalSuggestions instance) =>
    <String, dynamic>{
      'steps': ?instance.steps,
      'sleepMin': ?instance.sleepMin,
      'activeHours': ?instance.activeHours,
      'workoutsPerWeek': ?instance.workoutsPerWeek,
      'activeKcal': ?instance.activeKcal,
    };

GoalTargets _$GoalTargetsFromJson(Map<String, dynamic> json) => GoalTargets(
  steps: (json['steps'] as num).toInt(),
  sleepMin: (json['sleepMin'] as num).toInt(),
  activeHours: (json['activeHours'] as num).toInt(),
  workoutsPerWeek: (json['workoutsPerWeek'] as num).toInt(),
  activeKcal: (json['activeKcal'] as num).toInt(),
);

Map<String, dynamic> _$GoalTargetsToJson(GoalTargets instance) =>
    <String, dynamic>{
      'steps': instance.steps,
      'sleepMin': instance.sleepMin,
      'activeHours': instance.activeHours,
      'workoutsPerWeek': instance.workoutsPerWeek,
      'activeKcal': instance.activeKcal,
    };

Goals _$GoalsFromJson(Map<String, dynamic> json) => Goals(
  limits: GoalLimits.fromJson(json['limits'] as Map<String, dynamic>),
  steps: (json['steps'] as num?)?.toInt(),
  sleepMin: (json['sleepMin'] as num?)?.toInt(),
  activeHours: (json['activeHours'] as num?)?.toInt(),
  workoutsPerWeek: (json['workoutsPerWeek'] as num?)?.toInt(),
  activeKcal: (json['activeKcal'] as num?)?.toInt(),
  suggested: json['suggested'] == null
      ? null
      : GoalSuggestions.fromJson(json['suggested'] as Map<String, dynamic>),
);

Map<String, dynamic> _$GoalsToJson(Goals instance) => <String, dynamic>{
  'steps': ?instance.steps,
  'sleepMin': ?instance.sleepMin,
  'activeHours': ?instance.activeHours,
  'workoutsPerWeek': ?instance.workoutsPerWeek,
  'activeKcal': ?instance.activeKcal,
  'limits': instance.limits.toJson(),
  'suggested': ?instance.suggested?.toJson(),
};
