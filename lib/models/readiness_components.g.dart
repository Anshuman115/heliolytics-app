// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'readiness_components.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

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
  );
}

Map<String, dynamic> _$ReadinessComponentsToJson(
  ReadinessComponents instance,
) => <String, dynamic>{
  'status': _$ReadinessStatusEnumMap[instance.status]!,
  'baselineNights': instance.baselineNights,
  'flags': instance.flags,
};

const _$ReadinessStatusEnumMap = {
  ReadinessStatus.scored: 'scored',
  ReadinessStatus.calibrating: 'calibrating',
  ReadinessStatus.noBaseline: 'no_baseline',
  ReadinessStatus.noData: 'no_data',
};
