// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recovery_baseline.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecoveryBaseline _$RecoveryBaselineFromJson(Map<String, dynamic> json) =>
    RecoveryBaseline(
      average: (json['average'] as num?)?.toInt(),
      nightsScored: (json['nightsScored'] as num).toInt(),
    );

Map<String, dynamic> _$RecoveryBaselineToJson(RecoveryBaseline instance) =>
    <String, dynamic>{
      'average': instance.average,
      'nightsScored': instance.nightsScored,
    };
