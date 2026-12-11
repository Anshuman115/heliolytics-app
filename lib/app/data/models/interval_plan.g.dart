// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'interval_plan.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

IntervalPlan _$IntervalPlanFromJson(Map<String, dynamic> json) => IntervalPlan(
  id: json['id'] as String,
  name: json['name'] as String,
  reps: (json['reps'] as num).toInt(),
  restSec: (json['restSec'] as num).toInt(),
  sportId: json['sportId'] as String,
  repDistanceM: (json['repDistanceM'] as num?)?.toInt(),
  repSec: (json['repSec'] as num?)?.toInt(),
);

Map<String, dynamic> _$IntervalPlanToJson(IntervalPlan instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'reps': instance.reps,
      'repDistanceM': instance.repDistanceM,
      'repSec': instance.repSec,
      'restSec': instance.restSec,
      'sportId': instance.sportId,
    };
