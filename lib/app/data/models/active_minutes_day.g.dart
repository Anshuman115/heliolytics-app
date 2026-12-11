// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'active_minutes_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActiveMinutesHour _$ActiveMinutesHourFromJson(Map<String, dynamic> json) =>
    ActiveMinutesHour(
      hour: (json['hour'] as num).toInt(),
      moderate: (json['moderate'] as num?)?.toInt() ?? 0,
      vigorous: (json['vigorous'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ActiveMinutesHourToJson(ActiveMinutesHour instance) =>
    <String, dynamic>{
      'hour': instance.hour,
      'moderate': instance.moderate,
      'vigorous': instance.vigorous,
    };

ActiveMinutesDayTotal _$ActiveMinutesDayTotalFromJson(
  Map<String, dynamic> json,
) => ActiveMinutesDayTotal(
  dayKey: json['dayKey'] as String,
  total7: (json['total7'] as num?)?.toInt(),
);

Map<String, dynamic> _$ActiveMinutesDayTotalToJson(
  ActiveMinutesDayTotal instance,
) => <String, dynamic>{'dayKey': instance.dayKey, 'total7': instance.total7};

ActiveMinutesDay _$ActiveMinutesDayFromJson(Map<String, dynamic> json) =>
    ActiveMinutesDay(
      dayKey: json['dayKey'] as String,
      moderate: (json['moderate'] as num?)?.toInt(),
      vigorous: (json['vigorous'] as num?)?.toInt(),
      hourly:
          (json['hourly'] as List<dynamic>?)
              ?.map(
                (e) => ActiveMinutesHour.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
      total7: (json['total7'] as num?)?.toInt(),
      aim: (json['aim'] as num?)?.toInt() ?? 150,
      series30:
          (json['series30'] as List<dynamic>?)
              ?.map(
                (e) =>
                    ActiveMinutesDayTotal.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );

Map<String, dynamic> _$ActiveMinutesDayToJson(ActiveMinutesDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'moderate': instance.moderate,
      'vigorous': instance.vigorous,
      'hourly': instance.hourly.map((e) => e.toJson()).toList(),
      'total7': instance.total7,
      'aim': instance.aim,
      'series30': instance.series30.map((e) => e.toJson()).toList(),
    };
