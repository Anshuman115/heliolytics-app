import 'package:json_annotation/json_annotation.dart';

part 'workout_recording_seed.g.dart';

/// One track point of the recording capability, at [atSec] seconds after the
/// workout started.
@JsonSerializable()
class WorkoutRecordingTrackPoint {
  const WorkoutRecordingTrackPoint({
    required this.atSec,
    required this.lat,
    required this.lng,
  });

  final int atSec;
  final double lat;
  final double lng;

  factory WorkoutRecordingTrackPoint.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingTrackPointFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingTrackPointToJson(this);
}

/// The GPS feed of the recording capability.
@JsonSerializable()
class WorkoutRecordingGps {
  const WorkoutRecordingGps({
    required this.accuracyM,
    required this.finding,
    required this.findingElapsedSec,
    this.track = const <WorkoutRecordingTrackPoint>[],
  });

  /// The latest fix's horizontal accuracy in metres.
  final int accuracyM;

  /// True while the phone has no fix yet.
  @JsonKey(defaultValue: false)
  final bool finding;

  /// Time the workout has run while still finding a fix.
  final int findingElapsedSec;

  /// The route recorded so far.
  @JsonKey(defaultValue: <WorkoutRecordingTrackPoint>[])
  final List<WorkoutRecordingTrackPoint> track;

  factory WorkoutRecordingGps.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingGpsFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingGpsToJson(this);
}

/// The distance and pace the phone estimates from steps, for a weak or absent
/// GPS fix.
@JsonSerializable()
class WorkoutRecordingSteps {
  const WorkoutRecordingSteps({
    required this.distanceM,
    required this.paceSecPerKm,
  });

  final int distanceM;
  final int paceSecPerKm;

  factory WorkoutRecordingSteps.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingStepsFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingStepsToJson(this);
}

/// Biggest pack of lap lengths the fixture represents.
@JsonSerializable()
class WorkoutRecordingLap {
  const WorkoutRecordingLap({required this.sec});

  /// How long the completed lap lasted.
  final int sec;

  factory WorkoutRecordingLap.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingLapFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingLapToJson(this);
}

/// `assets/fixtures/capabilities/workout-recording.json`: the phone values a
/// live distance workout shows.
///
/// This is a capability fixture, not a server route. Ticket 136 replaces the
/// source with real GPS, pedometer, timer and energy readings; until then the
/// recorder seeds every live workout from this file.
@JsonSerializable()
class WorkoutRecordingSeed {
  const WorkoutRecordingSeed({
    required this.elapsedSec,
    required this.distanceM,
    required this.paceSecPerKm,
    required this.avgPaceSecPerKm,
    required this.steps,
    required this.kcal,
    required this.avgHr,
    required this.findingAvgHr,
    required this.autoPauseAfterSec,
    required this.stillSinceSec,
    required this.gps,
    required this.stepsEstimate,
    this.laps = const <WorkoutRecordingLap>[],
  });

  final int elapsedSec;
  final int distanceM;
  final int paceSecPerKm;
  final int avgPaceSecPerKm;
  final int steps;
  final int kcal;
  final int avgHr;
  final int findingAvgHr;

  /// How long without movement the phone waits before it offers to end the
  /// workout while the heart rate is in zone 1.
  final int autoPauseAfterSec;

  /// How long the phone says the user has been still, in seconds.
  final int stillSinceSec;

  final WorkoutRecordingGps gps;
  final WorkoutRecordingSteps stepsEstimate;

  /// The completed laps, oldest first.
  @JsonKey(defaultValue: <WorkoutRecordingLap>[])
  final List<WorkoutRecordingLap> laps;

  factory WorkoutRecordingSeed.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingSeedFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingSeedToJson(this);
}
