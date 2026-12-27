// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'journal.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

JournalDay _$JournalDayFromJson(Map<String, dynamic> json) => JournalDay(
  dayKey: json['dayKey'] as String,
  tags:
      (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  text: json['text'] as String? ?? '',
);

Map<String, dynamic> _$JournalDayToJson(JournalDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'tags': instance.tags,
      'text': instance.text,
    };

Journal _$JournalFromJson(Map<String, dynamic> json) => Journal(
  days:
      (json['days'] as List<dynamic>?)
          ?.map((e) => JournalDay.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  ownTags:
      (json['ownTags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$JournalToJson(Journal instance) => <String, dynamic>{
  'days': instance.days.map((e) => e.toJson()).toList(),
  'ownTags': instance.ownTags,
};

JournalEffects _$JournalEffectsFromJson(Map<String, dynamic> json) =>
    JournalEffects(
      effects:
          (json['effects'] as List<dynamic>?)
              ?.map((e) => JournalEffect.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      waiting:
          (json['waiting'] as List<dynamic>?)
              ?.map((e) => JournalWaiting.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$JournalEffectsToJson(JournalEffects instance) =>
    <String, dynamic>{
      'effects': instance.effects.map((e) => e.toJson()).toList(),
      'waiting': instance.waiting.map((e) => e.toJson()).toList(),
    };

JournalEffect _$JournalEffectFromJson(Map<String, dynamic> json) =>
    JournalEffect(
      tag: json['tag'] as String,
      withNights: (json['withNights'] as num).toInt(),
      otherNights: (json['otherNights'] as num).toInt(),
      metrics:
          (json['metrics'] as List<dynamic>?)
              ?.map(
                (e) => JournalEffectMetric.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );

Map<String, dynamic> _$JournalEffectToJson(JournalEffect instance) =>
    <String, dynamic>{
      'tag': instance.tag,
      'withNights': instance.withNights,
      'otherNights': instance.otherNights,
      'metrics': instance.metrics.map((e) => e.toJson()).toList(),
    };

JournalEffectMetric _$JournalEffectMetricFromJson(Map<String, dynamic> json) =>
    JournalEffectMetric(
      metric: $enumDecode(
        _$JournalMetricEnumMap,
        json['metric'],
        unknownValue: JournalMetric.unknown,
      ),
      change: (json['change'] as num).toDouble(),
    );

Map<String, dynamic> _$JournalEffectMetricToJson(
  JournalEffectMetric instance,
) => <String, dynamic>{
  'metric': _$JournalMetricEnumMap[instance.metric]!,
  'change': instance.change,
};

const _$JournalMetricEnumMap = {
  JournalMetric.hrv: 'hrv',
  JournalMetric.restingHr: 'restingHr',
  JournalMetric.sleepMins: 'sleepMins',
  JournalMetric.sleepScore: 'sleepScore',
  JournalMetric.readiness: 'readiness',
  JournalMetric.unknown: 'unknown',
};

JournalWaiting _$JournalWaitingFromJson(Map<String, dynamic> json) =>
    JournalWaiting(
      tag: json['tag'] as String,
      nights: (json['nights'] as num).toInt(),
      need: (json['need'] as num).toInt(),
    );

Map<String, dynamic> _$JournalWaitingToJson(JournalWaiting instance) =>
    <String, dynamic>{
      'tag': instance.tag,
      'nights': instance.nights,
      'need': instance.need,
    };
