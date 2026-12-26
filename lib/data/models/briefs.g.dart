// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'briefs.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Briefs _$BriefsFromJson(Map<String, dynamic> json) => Briefs(
  dayKey: json['dayKey'] as String,
  morning: json['morning'] == null
      ? null
      : Brief.fromJson(json['morning'] as Map<String, dynamic>),
  week: json['week'] == null
      ? null
      : Brief.fromJson(json['week'] as Map<String, dynamic>),
  writing: json['writing'] as bool? ?? false,
);

Map<String, dynamic> _$BriefsToJson(Briefs instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'morning': instance.morning?.toJson(),
  'week': instance.week?.toJson(),
  'writing': instance.writing,
};

Brief _$BriefFromJson(Map<String, dynamic> json) =>
    Brief(text: json['text'] as String);

Map<String, dynamic> _$BriefToJson(Brief instance) => <String, dynamic>{
  'text': instance.text,
};
