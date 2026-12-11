// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'readiness_components.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadinessContributor _$ReadinessContributorFromJson(
  Map<String, dynamic> json,
) => ReadinessContributor(
  name: json['name'] as String,
  value: (json['value'] as num?)?.toDouble(),
  delta: (json['delta'] as num?)?.toDouble(),
  x: (json['x'] as num?)?.toDouble(),
  center: (json['center'] as num?)?.toDouble(),
  sd: (json['sd'] as num?)?.toDouble(),
  n: (json['n'] as num?)?.toInt(),
  nights: (json['nights'] as num?)?.toInt(),
  z: (json['z'] as num?)?.toDouble(),
  sub: (json['sub'] as num?)?.toDouble(),
  weight: (json['weight'] as num?)?.toDouble(),
  points: (json['points'] as num?)?.toDouble(),
  series7: (json['series7'] as List<dynamic>?)
      ?.map((e) => (e as num?)?.toDouble())
      .toList(),
  effect: $enumDecodeNullable(
    _$ContributorEffectEnumMap,
    json['effect'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
);

Map<String, dynamic> _$ReadinessContributorToJson(
  ReadinessContributor instance,
) => <String, dynamic>{
  'name': instance.name,
  'value': instance.value,
  'delta': instance.delta,
  'x': ?instance.x,
  'center': ?instance.center,
  'sd': ?instance.sd,
  'n': ?instance.n,
  'nights': ?instance.nights,
  'z': ?instance.z,
  'sub': ?instance.sub,
  'weight': ?instance.weight,
  'points': ?instance.points,
  'series7': ?instance.series7,
  'effect': ?_$ContributorEffectEnumMap[instance.effect],
};

const _$ContributorEffectEnumMap = {
  ContributorEffect.helping: 'helping',
  ContributorEffect.normal: 'normal',
  ContributorEffect.holdingBackALittle: 'holdingBackALittle',
  ContributorEffect.holdingBack: 'holdingBack',
};

ReadinessComponents _$ReadinessComponentsFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['flags'],
    disallowNullValues: const ['flags'],
  );
  return ReadinessComponents(
    status: ReadinessStatus.fromWire(json['status']),
    baselineNights: (json['baselineNights'] as num).toInt(),
    flags:
        (json['flags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
        const [],
    contributors:
        (json['components'] as List<dynamic>?)
            ?.map(
              (e) => ReadinessContributor.fromJson(e as Map<String, dynamic>),
            )
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$ReadinessComponentsToJson(
  ReadinessComponents instance,
) => <String, dynamic>{
  'status': _$ReadinessStatusEnumMap[instance.status]!,
  'baselineNights': instance.baselineNights,
  'flags': instance.flags,
  'components': instance.contributors.map((e) => e.toJson()).toList(),
};

const _$ReadinessStatusEnumMap = {
  ReadinessStatus.scored: 'scored',
  ReadinessStatus.calibrating: 'calibrating',
  ReadinessStatus.noBaseline: 'no_baseline',
  ReadinessStatus.noData: 'no_data',
};
