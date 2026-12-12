// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SleepStagePoint _$SleepStagePointFromJson(Map<String, dynamic> json) =>
    SleepStagePoint(
      start: const UtcDateTimeConverter().fromJson(json['start'] as String),
      end: const UtcDateTimeConverter().fromJson(json['end'] as String),
      type: (json['type'] as num).toInt(),
    );

Map<String, dynamic> _$SleepStagePointToJson(SleepStagePoint instance) =>
    <String, dynamic>{
      'start': const UtcDateTimeConverter().toJson(instance.start),
      'end': const UtcDateTimeConverter().toJson(instance.end),
      'type': instance.type,
    };

SleepSession _$SleepSessionFromJson(Map<String, dynamic> json) {
  $checkKeys(json, requiredKeys: const ['stages']);
  return SleepSession(
    id: json['id'] as String?,
    startedAt: const UtcDateTimeConverter().fromJson(
      json['startedAt'] as String,
    ),
    endedAt: const UtcDateTimeConverter().fromJson(json['endedAt'] as String),
    score: (json['score'] as num?)?.toInt(),
    totalMins: (json['totalMins'] as num).toInt(),
    deepMins: (json['deepMins'] as num).toInt(),
    remMins: (json['remMins'] as num).toInt(),
    lightMins: (json['lightMins'] as num).toInt(),
    wakeMins: (json['wakeMins'] as num).toInt(),
    stagesTruncated: json['stagesTruncated'] as bool? ?? false,
    wakes: (json['wakes'] as num?)?.toInt(),
    stages:
        (json['stages'] as List<dynamic>?)
            ?.map((e) => SleepStagePoint.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$SleepSessionToJson(SleepSession instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': const UtcDateTimeConverter().toJson(instance.endedAt),
      'score': instance.score,
      'totalMins': instance.totalMins,
      'deepMins': instance.deepMins,
      'remMins': instance.remMins,
      'lightMins': instance.lightMins,
      'wakeMins': instance.wakeMins,
      'stagesTruncated': instance.stagesTruncated,
      'wakes': ?instance.wakes,
      'stages': instance.stages.map((e) => e.toJson()).toList(),
    };

SleepDay _$SleepDayFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['naps'],
    disallowNullValues: const ['naps'],
  );
  return SleepDay(
    dayKey: json['dayKey'] as String,
    main: json['main'] == null
        ? null
        : SleepSession.fromJson(json['main'] as Map<String, dynamic>),
    naps:
        (json['naps'] as List<dynamic>?)
            ?.map((e) => SleepSession.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$SleepDayToJson(SleepDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'main': instance.main?.toJson(),
  'naps': instance.naps.map((e) => e.toJson()).toList(),
};
