// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_recording_seed.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutRecordingTrackPoint _$WorkoutRecordingTrackPointFromJson(
  Map<String, dynamic> json,
) => WorkoutRecordingTrackPoint(
  atSec: (json['atSec'] as num).toInt(),
  lat: (json['lat'] as num).toDouble(),
  lng: (json['lng'] as num).toDouble(),
);

Map<String, dynamic> _$WorkoutRecordingTrackPointToJson(
  WorkoutRecordingTrackPoint instance,
) => <String, dynamic>{
  'atSec': instance.atSec,
  'lat': instance.lat,
  'lng': instance.lng,
};

WorkoutRecordingGps _$WorkoutRecordingGpsFromJson(Map<String, dynamic> json) =>
    WorkoutRecordingGps(
      accuracyM: (json['accuracyM'] as num).toInt(),
      finding: json['finding'] as bool? ?? false,
      findingElapsedSec: (json['findingElapsedSec'] as num).toInt(),
      track:
          (json['track'] as List<dynamic>?)
              ?.map(
                (e) => WorkoutRecordingTrackPoint.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );

Map<String, dynamic> _$WorkoutRecordingGpsToJson(
  WorkoutRecordingGps instance,
) => <String, dynamic>{
  'accuracyM': instance.accuracyM,
  'finding': instance.finding,
  'findingElapsedSec': instance.findingElapsedSec,
  'track': instance.track.map((e) => e.toJson()).toList(),
};

WorkoutRecordingSteps _$WorkoutRecordingStepsFromJson(
  Map<String, dynamic> json,
) => WorkoutRecordingSteps(
  distanceM: (json['distanceM'] as num).toInt(),
  paceSecPerKm: (json['paceSecPerKm'] as num).toInt(),
);

Map<String, dynamic> _$WorkoutRecordingStepsToJson(
  WorkoutRecordingSteps instance,
) => <String, dynamic>{
  'distanceM': instance.distanceM,
  'paceSecPerKm': instance.paceSecPerKm,
};

WorkoutRecordingLap _$WorkoutRecordingLapFromJson(Map<String, dynamic> json) =>
    WorkoutRecordingLap(sec: (json['sec'] as num).toInt());

Map<String, dynamic> _$WorkoutRecordingLapToJson(
  WorkoutRecordingLap instance,
) => <String, dynamic>{'sec': instance.sec};

WorkoutRecordingSeed _$WorkoutRecordingSeedFromJson(
  Map<String, dynamic> json,
) => WorkoutRecordingSeed(
  elapsedSec: (json['elapsedSec'] as num).toInt(),
  distanceM: (json['distanceM'] as num).toInt(),
  paceSecPerKm: (json['paceSecPerKm'] as num).toInt(),
  avgPaceSecPerKm: (json['avgPaceSecPerKm'] as num).toInt(),
  steps: (json['steps'] as num).toInt(),
  kcal: (json['kcal'] as num).toInt(),
  avgHr: (json['avgHr'] as num).toInt(),
  findingAvgHr: (json['findingAvgHr'] as num).toInt(),
  autoPauseAfterSec: (json['autoPauseAfterSec'] as num).toInt(),
  stillSinceSec: (json['stillSinceSec'] as num).toInt(),
  gps: WorkoutRecordingGps.fromJson(json['gps'] as Map<String, dynamic>),
  stepsEstimate: WorkoutRecordingSteps.fromJson(
    json['stepsEstimate'] as Map<String, dynamic>,
  ),
  laps:
      (json['laps'] as List<dynamic>?)
          ?.map((e) => WorkoutRecordingLap.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$WorkoutRecordingSeedToJson(
  WorkoutRecordingSeed instance,
) => <String, dynamic>{
  'elapsedSec': instance.elapsedSec,
  'distanceM': instance.distanceM,
  'paceSecPerKm': instance.paceSecPerKm,
  'avgPaceSecPerKm': instance.avgPaceSecPerKm,
  'steps': instance.steps,
  'kcal': instance.kcal,
  'avgHr': instance.avgHr,
  'findingAvgHr': instance.findingAvgHr,
  'autoPauseAfterSec': instance.autoPauseAfterSec,
  'stillSinceSec': instance.stillSinceSec,
  'gps': instance.gps.toJson(),
  'stepsEstimate': instance.stepsEstimate.toJson(),
  'laps': instance.laps.map((e) => e.toJson()).toList(),
};
