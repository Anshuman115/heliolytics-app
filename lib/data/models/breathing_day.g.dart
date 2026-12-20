// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'breathing_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BreathingBand _$BreathingBandFromJson(Map<String, dynamic> json) =>
    BreathingBand(
      low: (json['low'] as num?)?.toDouble(),
      high: (json['high'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$BreathingBandToJson(BreathingBand instance) =>
    <String, dynamic>{'low': instance.low, 'high': instance.high};

BreathingNight _$BreathingNightFromJson(Map<String, dynamic> json) =>
    BreathingNight(
      dayKey: json['dayKey'] as String,
      perHour: (json['perHour'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$BreathingNightToJson(BreathingNight instance) =>
    <String, dynamic>{'dayKey': instance.dayKey, 'perHour': instance.perHour};

BreathingDay _$BreathingDayFromJson(Map<String, dynamic> json) => BreathingDay(
  dayKey: json['dayKey'] as String,
  events: (json['events'] as num?)?.toInt(),
  perHour: (json['perHour'] as num?)?.toDouble(),
  band: json['band'] == null
      ? null
      : BreathingBand.fromJson(json['band'] as Map<String, dynamic>),
  nights7:
      (json['nights7'] as List<dynamic>?)
          ?.map((e) => BreathingNight.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  reason: json['reason'] as String?,
);

Map<String, dynamic> _$BreathingDayToJson(BreathingDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'events': instance.events,
      'perHour': instance.perHour,
      'band': instance.band?.toJson(),
      'nights7': instance.nights7.map((e) => e.toJson()).toList(),
      'reason': instance.reason,
    };
