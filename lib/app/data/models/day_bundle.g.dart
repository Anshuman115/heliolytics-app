// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'day_bundle.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DayBundle _$DayBundleFromJson(Map<String, dynamic> json) => DayBundle(
  day: json['day'] == null
      ? null
      : DayMetric.fromJson(json['day'] as Map<String, dynamic>),
  sleep: json['sleep'] == null
      ? null
      : SleepDay.fromJson(json['sleep'] as Map<String, dynamic>),
  activities:
      (json['activities'] as List<dynamic>?)
          ?.map((e) => ActivityMetric.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$DayBundleToJson(DayBundle instance) => <String, dynamic>{
  'day': instance.day?.toJson(),
  'sleep': instance.sleep?.toJson(),
  'activities': instance.activities.map((e) => e.toJson()).toList(),
};
