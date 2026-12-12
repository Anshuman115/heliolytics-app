// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'compare_series.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CompareDay _$CompareDayFromJson(Map<String, dynamic> json) => CompareDay(
  dayKey: json['dayKey'] as String,
  a: (json['a'] as num?)?.toDouble(),
  b: (json['b'] as num?)?.toDouble(),
  state: const _CompareDayStateConverter().fromJson(json['state']),
);

Map<String, dynamic> _$CompareDayToJson(CompareDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'a': instance.a,
      'b': instance.b,
      'state': ?const _CompareDayStateConverter().toJson(instance.state),
    };

CompareSeries _$CompareSeriesFromJson(Map<String, dynamic> json) =>
    CompareSeries(
      range: json['range'] as String,
      metrics: (json['metrics'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      sharedDays: (json['sharedDays'] as num).toInt(),
      movedTogetherDays: (json['movedTogetherDays'] as num?)?.toInt(),
      link: const _CompareLinkConverter().fromJson(json['link']),
      series:
          (json['series'] as List<dynamic>?)
              ?.map((e) => CompareDay.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <CompareDay>[],
    );

Map<String, dynamic> _$CompareSeriesToJson(CompareSeries instance) =>
    <String, dynamic>{
      'range': instance.range,
      'metrics': instance.metrics,
      'sharedDays': instance.sharedDays,
      'movedTogetherDays': ?instance.movedTogetherDays,
      'link': ?const _CompareLinkConverter().toJson(instance.link),
      'series': instance.series.map((e) => e.toJson()).toList(),
    };
