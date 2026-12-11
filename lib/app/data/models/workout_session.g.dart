// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutLap _$WorkoutLapFromJson(Map<String, dynamic> json) => WorkoutLap(
  n: (json['n'] as num).toInt(),
  at: const UtcDateTimeConverter().fromJson(json['at'] as String),
  distanceM: (json['distanceM'] as num?)?.toInt(),
);

Map<String, dynamic> _$WorkoutLapToJson(WorkoutLap instance) =>
    <String, dynamic>{
      'n': instance.n,
      'at': const UtcDateTimeConverter().toJson(instance.at),
      'distanceM': ?instance.distanceM,
    };

WorkoutPause _$WorkoutPauseFromJson(Map<String, dynamic> json) => WorkoutPause(
  startedAt: const UtcDateTimeConverter().fromJson(json['startedAt'] as String),
  endedAt: _$JsonConverterFromJson<String, DateTime>(
    json['endedAt'],
    const UtcDateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$WorkoutPauseToJson(WorkoutPause instance) =>
    <String, dynamic>{
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.endedAt,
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

WorkoutTrackPoint _$WorkoutTrackPointFromJson(Map<String, dynamic> json) =>
    WorkoutTrackPoint(
      at: const UtcDateTimeConverter().fromJson(json['ts'] as String),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      accM: (json['accM'] as num?)?.toInt(),
      hr: (json['hr'] as num?)?.toInt(),
      distanceM: (json['distanceM'] as num?)?.toInt(),
    );

Map<String, dynamic> _$WorkoutTrackPointToJson(WorkoutTrackPoint instance) =>
    <String, dynamic>{
      'ts': const UtcDateTimeConverter().toJson(instance.at),
      'lat': instance.lat,
      'lng': instance.lng,
      'accM': ?instance.accM,
      'hr': ?instance.hr,
      'distanceM': ?instance.distanceM,
    };

WorkoutSession _$WorkoutSessionFromJson(
  Map<String, dynamic> json,
) => WorkoutSession(
  sportId: json['sportId'] as String,
  state: WorkoutSessionState.fromWire(json['state']),
  startedAt: const UtcDateTimeConverter().fromJson(json['startedAt'] as String),
  id: json['id'] as String?,
  endedAt: _$JsonConverterFromJson<String, DateTime>(
    json['endedAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  distanceM: (json['distanceM'] as num?)?.toInt(),
  paceSecPerKm: (json['paceSecPerKm'] as num?)?.toInt(),
  elapsedSec: (json['elapsedSec'] as num?)?.toInt(),
  steps: (json['steps'] as num?)?.toInt(),
  laps:
      (json['laps'] as List<dynamic>?)
          ?.map((e) => WorkoutLap.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  pauses:
      (json['pauses'] as List<dynamic>?)
          ?.map((e) => WorkoutPause.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  gps:
      (json['gps'] as List<dynamic>?)
          ?.map((e) => WorkoutTrackPoint.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$WorkoutSessionToJson(WorkoutSession instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'sportId': instance.sportId,
      'state': _$WorkoutSessionStateEnumMap[instance.state]!,
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.endedAt,
        const UtcDateTimeConverter().toJson,
      ),
      'distanceM': ?instance.distanceM,
      'paceSecPerKm': ?instance.paceSecPerKm,
      'elapsedSec': ?instance.elapsedSec,
      'steps': ?instance.steps,
      'laps': instance.laps.map((e) => e.toJson()).toList(),
      'pauses': instance.pauses.map((e) => e.toJson()).toList(),
      'gps': instance.gps.map((e) => e.toJson()).toList(),
    };

const _$WorkoutSessionStateEnumMap = {
  WorkoutSessionState.recording: 'recording',
  WorkoutSessionState.paused: 'paused',
  WorkoutSessionState.finished: 'finished',
};
