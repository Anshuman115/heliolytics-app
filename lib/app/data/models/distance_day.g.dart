// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'distance_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DistanceHour _$DistanceHourFromJson(Map<String, dynamic> json) => DistanceHour(
  hour: (json['hour'] as num).toInt(),
  routeM: (json['routeM'] as num?)?.toDouble() ?? 0,
  stepM: (json['stepM'] as num?)?.toDouble() ?? 0,
);

Map<String, dynamic> _$DistanceHourToJson(DistanceHour instance) =>
    <String, dynamic>{
      'hour': instance.hour,
      'routeM': instance.routeM,
      'stepM': instance.stepM,
    };

DistanceDayTotal _$DistanceDayTotalFromJson(Map<String, dynamic> json) =>
    DistanceDayTotal(
      dayKey: json['dayKey'] as String,
      m: (json['m'] as num?)?.toDouble(),
      classification: $enumDecodeNullable(
        _$DistanceDayBandEnumMap,
        json['classification'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$DistanceDayTotalToJson(DistanceDayTotal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'm': instance.m,
      'classification': ?_$DistanceDayBandEnumMap[instance.classification],
    };

const _$DistanceDayBandEnumMap = {
  DistanceDayBand.long: 'long',
  DistanceDayBand.usual: 'usual',
  DistanceDayBand.short: 'short',
};

DistanceDay _$DistanceDayFromJson(Map<String, dynamic> json) => DistanceDay(
  dayKey: json['dayKey'] as String,
  totalM: (json['totalM'] as num?)?.toDouble(),
  hourly:
      (json['hourly'] as List<dynamic>?)
          ?.map((e) => DistanceHour.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  strideM: (json['strideM'] as num?)?.toDouble(),
  routeIds:
      (json['routeIds'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  totals30:
      (json['totals30'] as List<dynamic>?)
          ?.map((e) => DistanceDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$DistanceDayToJson(DistanceDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'totalM': instance.totalM,
      'hourly': instance.hourly.map((e) => e.toJson()).toList(),
      'strideM': instance.strideM,
      'routeIds': instance.routeIds,
      'totals30': instance.totals30.map((e) => e.toJson()).toList(),
    };
