// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_setup.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutSetup _$WorkoutSetupFromJson(Map<String, dynamic> json) =>
    WorkoutSetup(
      outdoor: json['outdoor'] as bool? ?? false,
      buzzAbove: (json['buzzAbove'] as num?)?.toInt(),
    );

Map<String, dynamic> _$WorkoutSetupToJson(WorkoutSetup instance) =>
    <String, dynamic>{
      'outdoor': instance.outdoor,
      'buzzAbove': ?instance.buzzAbove,
    };
