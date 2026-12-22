// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'regularity_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RegularityUsual _$RegularityUsualFromJson(Map<String, dynamic> json) =>
    RegularityUsual(
      onset: json['onset'] as String?,
      wake: json['wake'] as String?,
    );

Map<String, dynamic> _$RegularityUsualToJson(RegularityUsual instance) =>
    <String, dynamic>{'onset': instance.onset, 'wake': instance.wake};

RegularityNight _$RegularityNightFromJson(Map<String, dynamic> json) =>
    RegularityNight(
      dayKey: json['dayKey'] as String,
      onset: json['onset'] as String?,
      wake: json['wake'] as String?,
      score: (json['score'] as num?)?.toInt(),
    );

Map<String, dynamic> _$RegularityNightToJson(RegularityNight instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'onset': instance.onset,
      'wake': instance.wake,
      'score': instance.score,
    };

RegularityNightScore _$RegularityNightScoreFromJson(
  Map<String, dynamic> json,
) => RegularityNightScore(
  dayKey: json['dayKey'] as String,
  score: (json['score'] as num?)?.toInt(),
);

Map<String, dynamic> _$RegularityNightScoreToJson(
  RegularityNightScore instance,
) => <String, dynamic>{'dayKey': instance.dayKey, 'score': instance.score};

RegularityDay _$RegularityDayFromJson(Map<String, dynamic> json) =>
    RegularityDay(
      dayKey: json['dayKey'] as String,
      index: (json['index'] as num?)?.toInt(),
      nightsUsed: (json['nightsUsed'] as num?)?.toInt() ?? 0,
      minNights: (json['minNights'] as num?)?.toInt() ?? 5,
      usual: json['usual'] == null
          ? null
          : RegularityUsual.fromJson(json['usual'] as Map<String, dynamic>),
      nights:
          (json['nights'] as List<dynamic>?)
              ?.map((e) => RegularityNight.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      series30:
          (json['series30'] as List<dynamic>?)
              ?.map(
                (e) => RegularityNightScore.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );

Map<String, dynamic> _$RegularityDayToJson(RegularityDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'index': instance.index,
      'nightsUsed': instance.nightsUsed,
      'minNights': instance.minNights,
      'usual': instance.usual?.toJson(),
      'nights': instance.nights.map((e) => e.toJson()).toList(),
      'series30': instance.series30.map((e) => e.toJson()).toList(),
    };
