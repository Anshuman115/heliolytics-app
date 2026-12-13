// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'battery_history.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BatteryHistoryPoint _$BatteryHistoryPointFromJson(Map<String, dynamic> json) =>
    BatteryHistoryPoint(
      at: const UtcDateTimeConverter().fromJson(json['at'] as String),
      level: (json['level'] as num).toInt(),
      chargeState: (json['chargeState'] as num?)?.toInt(),
      batteryLifeMin: (json['batteryLifeMin'] as num?)?.toInt(),
      chargeTimeMin: (json['chargeTimeMin'] as num?)?.toInt(),
    );

Map<String, dynamic> _$BatteryHistoryPointToJson(
  BatteryHistoryPoint instance,
) => <String, dynamic>{
  'at': const UtcDateTimeConverter().toJson(instance.at),
  'level': instance.level,
  'chargeState': ?instance.chargeState,
  'batteryLifeMin': ?instance.batteryLifeMin,
  'chargeTimeMin': ?instance.chargeTimeMin,
};

BatteryHistory _$BatteryHistoryFromJson(Map<String, dynamic> json) =>
    BatteryHistory(
      from: json['from'] as String,
      to: json['to'] as String,
      points:
          (json['points'] as List<dynamic>?)
              ?.map(
                (e) => BatteryHistoryPoint.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const <BatteryHistoryPoint>[],
      drainPerDayPct: _doubleOrNull(json['drainPerDayPct']),
      charges14: (json['charges14'] as num?)?.toInt(),
      lastFullChargeAt: _$JsonConverterFromJson<String, DateTime>(
        json['lastFullChargeAt'],
        const UtcDateTimeConverter().fromJson,
      ),
    );

Map<String, dynamic> _$BatteryHistoryToJson(BatteryHistory instance) =>
    <String, dynamic>{
      'from': instance.from,
      'to': instance.to,
      'points': instance.points.map((e) => e.toJson()).toList(),
      'drainPerDayPct': ?instance.drainPerDayPct,
      'charges14': ?instance.charges14,
      'lastFullChargeAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.lastFullChargeAt,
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
