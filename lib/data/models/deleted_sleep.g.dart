// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_sleep.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DeletedSleep _$DeletedSleepFromJson(Map<String, dynamic> json) => DeletedSleep(
  id: json['id'] as String,
  deletedAt: const UtcDateTimeConverter().fromJson(json['deletedAt'] as String),
  restoreUntil: const UtcDateTimeConverter().fromJson(
    json['restoreUntil'] as String,
  ),
  dayKey: json['dayKey'] as String?,
  start: _$JsonConverterFromJson<String, DateTime>(
    json['start'],
    const UtcDateTimeConverter().fromJson,
  ),
  end: _$JsonConverterFromJson<String, DateTime>(
    json['end'],
    const UtcDateTimeConverter().fromJson,
  ),
  nap: json['nap'] as bool? ?? false,
  score: (json['score'] as num?)?.toInt(),
);

Map<String, dynamic> _$DeletedSleepToJson(
  DeletedSleep instance,
) => <String, dynamic>{
  'id': instance.id,
  'deletedAt': const UtcDateTimeConverter().toJson(instance.deletedAt),
  'restoreUntil': const UtcDateTimeConverter().toJson(instance.restoreUntil),
  'dayKey': ?instance.dayKey,
  'start': ?_$JsonConverterToJson<String, DateTime>(
    instance.start,
    const UtcDateTimeConverter().toJson,
  ),
  'end': ?_$JsonConverterToJson<String, DateTime>(
    instance.end,
    const UtcDateTimeConverter().toJson,
  ),
  'nap': instance.nap,
  'score': ?instance.score,
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

DeletedSleepList _$DeletedSleepListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items'],
    disallowNullValues: const ['items'],
  );
  return DeletedSleepList(
    count: (json['count'] as num).toInt(),
    items:
        (json['items'] as List<dynamic>?)
            ?.map((e) => DeletedSleep.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$DeletedSleepListToJson(DeletedSleepList instance) =>
    <String, dynamic>{
      'count': instance.count,
      'items': instance.items.map((e) => e.toJson()).toList(),
    };
