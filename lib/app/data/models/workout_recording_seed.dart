import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';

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

/// One set, rep, round or period the recording capability has already
/// marked, at [atSec] seconds after the workout started.
@JsonSerializable()
class WorkoutRecordingEvent {
  const WorkoutRecordingEvent({
    required this.type,
    required this.n,
    required this.atSec,
    this.reps,
    this.kg,
    this.durationSec,
  });

  /// The kind of mark.
  @JsonKey(fromJson: WorkoutEventType.fromWire)
  final WorkoutEventType type;

  /// The mark's ordinal, from 1.
  final int n;

  /// Seconds after the workout started when the mark was placed.
  final int atSec;

  /// Reps in the set, for a set event.
  @JsonKey(includeIfNull: false)
  final int? reps;

  /// Weight in kilograms, for a set event.
  @JsonKey(includeIfNull: false)
  final int? kg;

  /// How long the set or period ran, in seconds.
  @JsonKey(includeIfNull: false)
  final int? durationSec;

  factory WorkoutRecordingEvent.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingEventFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingEventToJson(this);
}

/// `assets/fixtures/capabilities/workout-recording.json`: the phone values a
/// live workout shows.
///
/// This is a capability fixture, not a server route. Ticket 136 replaces the
/// source with real GPS, pedometer, timer, energy and heart-rate readings;
/// until then the recorder seeds every live workout from this file.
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
    this.startBpm,
    this.peakBpm,
    this.zoneMinutes = const <int>[],
    this.exercise,
    this.laps = const <WorkoutRecordingLap>[],
    this.events = const <WorkoutRecordingEvent>[],
    this.peakHrByRound = const <WorkoutRoundPeak>[],
    this.effort,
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

  /// The heart rate when the workout started, for the drop since then.
  @JsonKey(includeIfNull: false)
  final int? startBpm;

  /// The workout's peak heart rate so far.
  @JsonKey(includeIfNull: false)
  final int? peakBpm;

  /// Minutes spent in zones 1 to 5, in order.
  @JsonKey(defaultValue: <int>[])
  final List<int> zoneMinutes;

  /// The exercise the demo strength plan runs, for example `Bench press`.
  @JsonKey(includeIfNull: false)
  final String? exercise;

  /// The completed laps, oldest first.
  @JsonKey(defaultValue: <WorkoutRecordingLap>[])
  final List<WorkoutRecordingLap> laps;

  /// The sets, reps, rounds and periods already marked, oldest first.
  @JsonKey(defaultValue: <WorkoutRecordingEvent>[])
  final List<WorkoutRecordingEvent> events;

  /// The peak heart rate of each round already finished, in order.
  @JsonKey(defaultValue: <WorkoutRoundPeak>[])
  final List<WorkoutRoundPeak> peakHrByRound;

  /// The effort score the phone has computed so far.
  @JsonKey(includeIfNull: false)
  final int? effort;

  factory WorkoutRecordingSeed.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRecordingSeedFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRecordingSeedToJson(this);
}
