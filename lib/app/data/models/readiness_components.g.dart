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
);

Map<String, dynamic> _$ReadinessContributorToJson(
  ReadinessContributor instance,
) => <String, dynamic>{
  'name': instance.name,
  'value': instance.value,
  'delta': instance.delta,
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
