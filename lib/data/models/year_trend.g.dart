// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'year_trend.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

YearTrendPoint _$YearTrendPointFromJson(Map<String, dynamic> json) =>
    YearTrendPoint(
      weekStart: json['weekStart'] as String,
      avg: (json['avg'] as num?)?.toDouble(),
      daysWithData: (json['daysWithData'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$YearTrendPointToJson(YearTrendPoint instance) =>
    <String, dynamic>{
      'weekStart': instance.weekStart,
      'avg': instance.avg,
      'daysWithData': instance.daysWithData,
    };

YearTrendCounts _$YearTrendCountsFromJson(Map<String, dynamic> json) =>
    YearTrendCounts(
      good: (json['good'] as num?)?.toInt() ?? 0,
      fair: (json['fair'] as num?)?.toInt() ?? 0,
      low: (json['low'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$YearTrendCountsToJson(YearTrendCounts instance) =>
    <String, dynamic>{
      'good': instance.good,
      'fair': instance.fair,
      'low': instance.low,
    };

YearTrend _$YearTrendFromJson(Map<String, dynamic> json) => YearTrend(
  metricId: json['metricId'] as String,
  range: json['range'] as String,
  fromDayKey: json['from'] as String,
  toDayKey: json['to'] as String,
  counts: YearTrendCounts.fromJson(json['counts'] as Map<String, dynamic>),
  label: json['label'] as String?,
  points:
      (json['points'] as List<dynamic>?)
          ?.map((e) => YearTrendPoint.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$YearTrendToJson(YearTrend instance) => <String, dynamic>{
  'metricId': instance.metricId,
  'range': instance.range,
  'from': instance.fromDayKey,
  'to': instance.toDayKey,
  'label': ?instance.label,
  'points': instance.points.map((e) => e.toJson()).toList(),
  'counts': instance.counts.toJson(),
};
