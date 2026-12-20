// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nudges.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NudgeLink _$NudgeLinkFromJson(Map<String, dynamic> json) => NudgeLink(
  dayKey: json['dayKey'] as String?,
  metric: json['metric'] as String?,
);

Map<String, dynamic> _$NudgeLinkToJson(NudgeLink instance) => <String, dynamic>{
  'dayKey': ?instance.dayKey,
  'metric': ?instance.metric,
};

Nudge _$NudgeFromJson(Map<String, dynamic> json) => Nudge(
  id: json['id'] as String,
  type: json['type'] as String,
  at: const UtcDateTimeConverter().fromJson(json['at'] as String),
  value: (json['value'] as num?)?.toInt(),
  unit: json['unit'] as String?,
  atRest: json['atRest'] as bool?,
  read: json['read'] as bool? ?? false,
  clientId: json['clientId'] as String?,
  link: json['link'] == null
      ? null
      : NudgeLink.fromJson(json['link'] as Map<String, dynamic>),
  remindAt: _$JsonConverterFromJson<String, DateTime>(
    json['remindAt'],
    const UtcDateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$NudgeToJson(Nudge instance) => <String, dynamic>{
  'id': instance.id,
  'type': instance.type,
  'at': const UtcDateTimeConverter().toJson(instance.at),
  'value': ?instance.value,
  'unit': ?instance.unit,
  'atRest': ?instance.atRest,
  'read': instance.read,
  'clientId': instance.clientId,
  'link': ?instance.link?.toJson(),
  'remindAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.remindAt,
    const UtcDateTimeConverter().toJson,
  ),
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

NudgeCounts _$NudgeCountsFromJson(Map<String, dynamic> json) => NudgeCounts(
  all: (json['all'] as num?)?.toInt() ?? 0,
  health: (json['health'] as num?)?.toInt() ?? 0,
  system: (json['system'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$NudgeCountsToJson(NudgeCounts instance) =>
    <String, dynamic>{
      'all': instance.all,
      'health': instance.health,
      'system': instance.system,
    };

Nudges _$NudgesFromJson(Map<String, dynamic> json) => Nudges(
  unread: (json['unread'] as num?)?.toInt() ?? 0,
  counts: json['counts'] == null
      ? const NudgeCounts()
      : NudgeCounts.fromJson(json['counts'] as Map<String, dynamic>),
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => Nudge.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$NudgesToJson(Nudges instance) => <String, dynamic>{
  'unread': instance.unread,
  'counts': instance.counts.toJson(),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
