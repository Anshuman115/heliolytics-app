// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'heart_points_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HeartPointsSource _$HeartPointsSourceFromJson(Map<String, dynamic> json) =>
    HeartPointsSource(
      kind: json['kind'] as String,
      label: json['label'] as String?,
      points: (json['points'] as num?)?.toInt() ?? 0,
      refId: json['refId'] as String?,
    );

Map<String, dynamic> _$HeartPointsSourceToJson(HeartPointsSource instance) =>
    <String, dynamic>{
      'kind': instance.kind,
      'label': instance.label,
      'points': instance.points,
      'refId': ?instance.refId,
    };

HeartPointsPerDay _$HeartPointsPerDayFromJson(Map<String, dynamic> json) =>
    HeartPointsPerDay(
      dayKey: json['dayKey'] as String,
      points: (json['points'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HeartPointsPerDayToJson(HeartPointsPerDay instance) =>
    <String, dynamic>{'dayKey': instance.dayKey, 'points': instance.points};

HeartPointsDayTotal _$HeartPointsDayTotalFromJson(Map<String, dynamic> json) =>
    HeartPointsDayTotal(
      dayKey: json['dayKey'] as String,
      total7: (json['total7'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HeartPointsDayTotalToJson(
  HeartPointsDayTotal instance,
) => <String, dynamic>{'dayKey': instance.dayKey, 'total7': instance.total7};

HeartPointsDay _$HeartPointsDayFromJson(
  Map<String, dynamic> json,
) => HeartPointsDay(
  dayKey: json['dayKey'] as String,
  points: (json['points'] as num?)?.toInt(),
  total7: (json['total7'] as num?)?.toInt(),
  aim: (json['aim'] as num?)?.toInt() ?? 100,
  sources:
      (json['sources'] as List<dynamic>?)
          ?.map((e) => HeartPointsSource.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  days7:
      (json['days7'] as List<dynamic>?)
          ?.map((e) => HeartPointsPerDay.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  series30:
      (json['series30'] as List<dynamic>?)
          ?.map((e) => HeartPointsDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$HeartPointsDayToJson(HeartPointsDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'points': instance.points,
      'total7': instance.total7,
      'aim': instance.aim,
      'sources': instance.sources.map((e) => e.toJson()).toList(),
      'days7': instance.days7.map((e) => e.toJson()).toList(),
      'series30': instance.series30.map((e) => e.toJson()).toList(),
    };
