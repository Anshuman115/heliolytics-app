// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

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

WorkoutHrSample _$WorkoutHrSampleFromJson(Map<String, dynamic> json) =>
    WorkoutHrSample(
      at: const UtcDateTimeConverter().fromJson(json['ts'] as String),
      hr: (json['hr'] as num).toInt(),
    );

Map<String, dynamic> _$WorkoutHrSampleToJson(WorkoutHrSample instance) =>
    <String, dynamic>{
      'ts': const UtcDateTimeConverter().toJson(instance.at),
      'hr': instance.hr,
    };

WorkoutSession _$WorkoutSessionFromJson(
  Map<String, dynamic> json,
) => WorkoutSession(
  sportId: json['sportId'] as String,
  state: WorkoutSessionState.fromWire(json['state']),
  startedAt: const UtcDateTimeConverter().fromJson(json['startedAt'] as String),
  id: json['id'] as String?,
  sportFamily: $enumDecodeNullable(
    _$WorkoutSportFamilyEnumMap,
    json['sportFamily'],
  ),
  endedAt: _$JsonConverterFromJson<String, DateTime>(
    json['endedAt'],
    const UtcDateTimeConverter().fromJson,
  ),
  distanceM: (json['distanceM'] as num?)?.toInt(),
  paceSecPerKm: (json['paceSecPerKm'] as num?)?.toInt(),
  elapsedSec: (json['elapsedSec'] as num?)?.toInt(),
  steps: (json['steps'] as num?)?.toInt(),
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
  hrSamples:
      (json['hrSamples'] as List<dynamic>?)
          ?.map((e) => WorkoutHrSample.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$WorkoutSessionToJson(WorkoutSession instance) =>
    <String, dynamic>{
      'id': ?instance.id,
      'sportId': instance.sportId,
      'sportFamily': ?_$WorkoutSportFamilyEnumMap[instance.sportFamily],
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
      'pauses': instance.pauses.map((e) => e.toJson()).toList(),
      'gps': instance.gps.map((e) => e.toJson()).toList(),
      'hrSamples': instance.hrSamples.map((e) => e.toJson()).toList(),
    };

const _$WorkoutSportFamilyEnumMap = {
  WorkoutSportFamily.distance: 'distance',
  WorkoutSportFamily.indoorCardio: 'indoorCardio',
  WorkoutSportFamily.strength: 'strength',
  WorkoutSportFamily.mindBody: 'mindBody',
  WorkoutSportFamily.games: 'games',
  WorkoutSportFamily.other: 'other',
};

const _$WorkoutSessionStateEnumMap = {
  WorkoutSessionState.recording: 'recording',
  WorkoutSessionState.paused: 'paused',
  WorkoutSessionState.finished: 'finished',
};
