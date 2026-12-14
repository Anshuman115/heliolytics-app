// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wear_segments.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WearSegment _$WearSegmentFromJson(Map<String, dynamic> json) => WearSegment(
  start: json['start'] as String,
  end: json['end'] as String,
  state: json['state'] as String,
);

Map<String, dynamic> _$WearSegmentToJson(WearSegment instance) =>
    <String, dynamic>{
      'start': instance.start,
      'end': instance.end,
      'state': instance.state,
    };

WearSegmentsDay _$WearSegmentsDayFromJson(Map<String, dynamic> json) =>
    WearSegmentsDay(
      dayKey: json['dayKey'] as String,
      wornMin: (json['wornMin'] as num?)?.toInt(),
      partial: json['partial'] as bool? ?? false,
      thresholdMin: (json['thresholdMin'] as num?)?.toInt(),
      segments:
          (json['segments'] as List<dynamic>?)
              ?.map((e) => WearSegment.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <WearSegment>[],
    );

Map<String, dynamic> _$WearSegmentsDayToJson(WearSegmentsDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'wornMin': instance.wornMin,
      'partial': instance.partial,
      'thresholdMin': ?instance.thresholdMin,
      'segments': instance.segments.map((e) => e.toJson()).toList(),
    };

WearSegmentsRange _$WearSegmentsRangeFromJson(Map<String, dynamic> json) =>
    WearSegmentsRange(
      days:
          (json['days'] as List<dynamic>?)
              ?.map((e) => WearSegmentsDay.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <WearSegmentsDay>[],
    );

Map<String, dynamic> _$WearSegmentsRangeToJson(WearSegmentsRange instance) =>
    <String, dynamic>{'days': instance.days.map((e) => e.toJson()).toList()};
