// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rewards.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RewardsWeek _$RewardsWeekFromJson(Map<String, dynamic> json) => RewardsWeek(
  count: (json['count'] as num).toInt(),
  goal: (json['goal'] as num).toInt(),
  days:
      (json['days'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$RewardsWeekToJson(RewardsWeek instance) =>
    <String, dynamic>{
      'count': instance.count,
      'goal': instance.goal,
      'days': instance.days,
    };

RewardsStreak _$RewardsStreakFromJson(Map<String, dynamic> json) =>
    RewardsStreak(
      current: (json['current'] as num).toInt(),
      best: (json['best'] as num?)?.toInt(),
      weeks:
          (json['weeks'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const [],
    );

Map<String, dynamic> _$RewardsStreakToJson(RewardsStreak instance) =>
    <String, dynamic>{
      'current': instance.current,
      'best': ?instance.best,
      'weeks': instance.weeks,
    };

PersonalBest _$PersonalBestFromJson(Map<String, dynamic> json) => PersonalBest(
  kind: $enumDecodeNullable(
    _$BestKindEnumMap,
    json['kind'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  value: (json['value'] as num?)?.toInt(),
  unit: json['unit'] as String?,
  dayKey: json['dayKey'] as String?,
  activityId: json['activityId'] as String?,
  label: json['label'] as String?,
  how: json['how'] as String?,
);

Map<String, dynamic> _$PersonalBestToJson(PersonalBest instance) =>
    <String, dynamic>{
      'kind': ?_$BestKindEnumMap[instance.kind],
      'value': ?instance.value,
      'unit': ?instance.unit,
      'dayKey': ?instance.dayKey,
      'activityId': ?instance.activityId,
      'label': ?instance.label,
      'how': ?instance.how,
    };

const _$BestKindEnumMap = {
  BestKind.fastest1k: 'fastest1k',
  BestKind.fastest5k: 'fastest5k',
  BestKind.fastest10k: 'fastest10k',
  BestKind.longestRun: 'longestRun',
  BestKind.heaviestLift: 'heaviestLift',
  BestKind.mostSteps: 'mostSteps',
};

Badge _$BadgeFromJson(Map<String, dynamic> json) => Badge(
  id: json['id'] as String,
  group: $enumDecodeNullable(
    _$BadgeGroupEnumMap,
    json['group'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  earnedAt: _$JsonConverterFromJson<String, DateTime>(
    json['earnedAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  have: (json['have'] as num?)?.toInt(),
  need: (json['need'] as num?)?.toInt(),
  unit: json['unit'] as String?,
  name: json['name'] as String?,
  how: json['how'] as String?,
  icon: json['icon'] as String?,
  label: json['label'] as String?,
  measuredBy: json['measuredBy'] as String?,
);

Map<String, dynamic> _$BadgeToJson(Badge instance) => <String, dynamic>{
  'id': instance.id,
  'group': ?_$BadgeGroupEnumMap[instance.group],
  'earnedAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.earnedAt,
    const UtcDateTimeConverter().toJson,
  ),
  'have': ?instance.have,
  'need': ?instance.need,
  'unit': ?instance.unit,
  'name': ?instance.name,
  'how': ?instance.how,
  'icon': ?instance.icon,
  'label': ?instance.label,
  'measuredBy': ?instance.measuredBy,
};

const _$BadgeGroupEnumMap = {
  BadgeGroup.firsts: 'firsts',
  BadgeGroup.milestones: 'milestones',
  BadgeGroup.streaks: 'streaks',
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

Badges _$BadgesFromJson(Map<String, dynamic> json) => Badges(
  badges:
      (json['badges'] as List<dynamic>?)
          ?.map((e) => Badge.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$BadgesToJson(Badges instance) => <String, dynamic>{
  'badges': instance.badges.map((e) => e.toJson()).toList(),
};

NextBadge _$NextBadgeFromJson(Map<String, dynamic> json) => NextBadge(
  id: json['id'] as String,
  have: (json['have'] as num).toInt(),
  need: (json['need'] as num).toInt(),
  unit: json['unit'] as String?,
);

Map<String, dynamic> _$NextBadgeToJson(NextBadge instance) => <String, dynamic>{
  'id': instance.id,
  'have': instance.have,
  'need': instance.need,
  'unit': ?instance.unit,
};

BadgeProgress _$BadgeProgressFromJson(Map<String, dynamic> json) =>
    BadgeProgress(
      earned: (json['earned'] as num).toInt(),
      total: (json['total'] as num).toInt(),
    );

Map<String, dynamic> _$BadgeProgressToJson(BadgeProgress instance) =>
    <String, dynamic>{'earned': instance.earned, 'total': instance.total};

Rewards _$RewardsFromJson(Map<String, dynamic> json) => Rewards(
  week: RewardsWeek.fromJson(json['week'] as Map<String, dynamic>),
  streak: RewardsStreak.fromJson(json['streak'] as Map<String, dynamic>),
  bests:
      (json['bests'] as List<dynamic>?)
          ?.map((e) => PersonalBest.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  nextBadge: json['nextBadge'] == null
      ? null
      : NextBadge.fromJson(json['nextBadge'] as Map<String, dynamic>),
  badges: BadgeProgress.fromJson(json['badges'] as Map<String, dynamic>),
);

Map<String, dynamic> _$RewardsToJson(Rewards instance) => <String, dynamic>{
  'week': instance.week.toJson(),
  'streak': instance.streak.toJson(),
  'bests': instance.bests.map((e) => e.toJson()).toList(),
  'nextBadge': ?instance.nextBadge?.toJson(),
  'badges': instance.badges.toJson(),
};
