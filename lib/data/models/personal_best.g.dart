// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'personal_best.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PersonalBest _$PersonalBestFromJson(Map<String, dynamic> json) => PersonalBest(
  kind: $enumDecode(_$BestKindEnumMap, json['kind']),
  value: json['value'] as num,
  unit: json['unit'] as String,
  dayKey: json['dayKey'] as String,
  activityId: json['activityId'] as String?,
  label: json['label'] as String?,
);

Map<String, dynamic> _$PersonalBestToJson(PersonalBest instance) =>
    <String, dynamic>{
      'kind': _$BestKindEnumMap[instance.kind]!,
      'value': instance.value,
      'unit': instance.unit,
      'dayKey': instance.dayKey,
      'activityId': instance.activityId,
      'label': instance.label,
    };

const _$BestKindEnumMap = {
  BestKind.longestRun: 'longestRun',
  BestKind.fastest1k: 'fastest1k',
  BestKind.fastest5k: 'fastest5k',
  BestKind.fastest10k: 'fastest10k',
  BestKind.heaviestLift: 'heaviestLift',
  BestKind.mostSteps: 'mostSteps',
};

PersonalBests _$PersonalBestsFromJson(Map<String, dynamic> json) =>
    PersonalBests(
      bests: (json['bests'] as List<dynamic>)
          .map((e) => PersonalBest.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$PersonalBestsToJson(PersonalBests instance) =>
    <String, dynamic>{'bests': instance.bests.map((e) => e.toJson()).toList()};
