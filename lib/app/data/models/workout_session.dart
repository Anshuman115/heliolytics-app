import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';
import 'package:heliolytics/app/data/models/sport.dart';

part 'workout_session.g.dart';

/// The sport family the phone reports with a live workout.
enum WorkoutSportFamily {
  @JsonValue('distance')
  distance,
  @JsonValue('indoorCardio')
  indoorCardio,
  @JsonValue('strength')
  strength,
  @JsonValue('mindBody')
  mindBody,
  @JsonValue('games')
  games,
  @JsonValue('other')
  other;

  static WorkoutSportFamily fromWire(Object? raw) => switch (raw) {
    'distance' => distance,
    'indoorCardio' => indoorCardio,
    'strength' => strength,
    'mindBody' => mindBody,
    'games' => games,
    'other' => other,
    _ => throw FormatException('Unknown sport family: $raw'),
  };

  /// The family the sport chooser groups [family] under.
  static WorkoutSportFamily forSport(SportFamily family) => switch (family) {
    SportFamily.distance => distance,
    SportFamily.indoorCardio => indoorCardio,
    SportFamily.strengthIntervals => strength,
    SportFamily.mindBody => mindBody,
    SportFamily.games => games,
    SportFamily.other => other,
  };
}

/// The kind of mark a live workout records in its `events` list.
enum WorkoutEventType {
  @JsonValue('set')
  set,
  @JsonValue('rep')
  rep,
  @JsonValue('round')
  round,
  @JsonValue('period')
  period;

  static WorkoutEventType fromWire(Object? raw) => switch (raw) {
    'set' => set,
    'rep' => rep,
    'round' => round,
    'period' => period,
    _ => throw FormatException('Unknown workout event: $raw'),
  };
}

/// The plan a session in progress follows: the sets, reps and rest of a
/// strength session, and the exercise they belong to.
@JsonSerializable()
class WorkoutSessionPlan {
  const WorkoutSessionPlan({this.sets, this.reps, this.restSec, this.exercise});

  /// Sets in the plan.
  @JsonKey(includeIfNull: false)
  final int? sets;

  /// Reps in each set.
  @JsonKey(includeIfNull: false)
  final int? reps;

  /// Rest between sets, in seconds.
  @JsonKey(includeIfNull: false)
  final int? restSec;

  /// The exercise the sets belong to, for example `Bench press`.
  @JsonKey(includeIfNull: false)
  final String? exercise;

  factory WorkoutSessionPlan.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionPlanFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSessionPlanToJson(this);
}

/// One mark of a live workout: a set, a rep, a round or a period.
@JsonSerializable()
class WorkoutSessionEvent {
  const WorkoutSessionEvent({
    required this.type,
    required this.n,
    required this.at,
    this.reps,
    this.kg,
    this.durationSec,
  });

  /// The kind of mark.
  @JsonKey(fromJson: WorkoutEventType.fromWire)
  final WorkoutEventType type;

  /// The mark's ordinal, from 1.
  final int n;

  /// When the mark was placed.
  @UtcDateTimeConverter()
  final DateTime at;

  /// Reps in the set, for a set event.
  @JsonKey(includeIfNull: false)
  final int? reps;

  /// Weight in kilograms, for a set event.
  @JsonKey(includeIfNull: false)
  final int? kg;

  /// How long the set or period ran, in seconds.
  @JsonKey(includeIfNull: false)
  final int? durationSec;

  factory WorkoutSessionEvent.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionEventFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSessionEventToJson(this);
}

/// Peak heart rate of one round or set of a live workout.
@JsonSerializable()
class WorkoutRoundPeak {
  const WorkoutRoundPeak({required this.round, required this.bpm});

  /// The round's ordinal, from 1.
  final int round;

  /// The round's peak heart rate.
  final int bpm;

  factory WorkoutRoundPeak.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRoundPeakFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutRoundPeakToJson(this);
}

/// The state the phone reports for a live workout on
/// `PUT /api/workouts/{clientId}`.
enum WorkoutSessionState {
  @JsonValue('recording')
  recording,
  @JsonValue('paused')
  paused,
  @JsonValue('finished')
  finished;

  static WorkoutSessionState fromWire(Object? raw) => switch (raw) {
    'recording' => recording,
    'paused' => paused,
    'finished' => finished,
    _ => throw FormatException('Unknown workout state: $raw'),
  };
}

/// One lap marked during a live workout.
@JsonSerializable()
class WorkoutLap {
  const WorkoutLap({required this.n, required this.at, this.distanceM});

  /// The lap's ordinal, from 1.
  final int n;

  /// When the lap was marked.
  @UtcDateTimeConverter()
  final DateTime at;

  /// The session distance when the lap was marked, in metres.
  @JsonKey(includeIfNull: false)
  final int? distanceM;

  factory WorkoutLap.fromJson(Map<String, dynamic> json) =>
      _$WorkoutLapFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutLapToJson(this);
}

/// One pause segment of a live workout. A pause still running has no
/// [endedAt] yet.
@JsonSerializable()
class WorkoutPause {
  const WorkoutPause({required this.startedAt, this.endedAt});

  /// When the phone stopped recording.
  @UtcDateTimeConverter()
  final DateTime startedAt;

  /// When recording resumed; null while the pause is still running.
  @JsonKey(includeIfNull: false)
  @UtcDateTimeConverter()
  final DateTime? endedAt;

  factory WorkoutPause.fromJson(Map<String, dynamic> json) =>
      _$WorkoutPauseFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutPauseToJson(this);
}

/// One track point the phone recorded. The stored workout returns the points
/// as `gps`; the phone sends the same points as `samples`.
@JsonSerializable()
class WorkoutTrackPoint {
  const WorkoutTrackPoint({
    required this.at,
    required this.lat,
    required this.lng,
    this.accM,
    this.hr,
    this.distanceM,
  });

  /// When the point was recorded.
  @JsonKey(name: 'ts')
  @UtcDateTimeConverter()
  final DateTime at;

  final double lat;
  final double lng;

  /// Horizontal accuracy in metres.
  @JsonKey(includeIfNull: false)
  final int? accM;

  /// Heart rate at the point, from the strap.
  @JsonKey(includeIfNull: false)
  final int? hr;

  /// The session distance at the point, in metres.
  @JsonKey(includeIfNull: false)
  final int? distanceM;

  factory WorkoutTrackPoint.fromJson(Map<String, dynamic> json) =>
      _$WorkoutTrackPointFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutTrackPointToJson(this);
}

/// One heart-rate reading of a live workout, at most one per second.
///
/// The phone sends it as a `samples` entry `{ts, hr}`; the entry has no
/// `lat` or `lng` because the reading carries no position.
@JsonSerializable()
class WorkoutHrSample {
  const WorkoutHrSample({required this.at, required this.hr});

  /// When the strap reported the reading.
  @JsonKey(name: 'ts')
  @UtcDateTimeConverter()
  final DateTime at;

  /// The heart rate in bpm.
  final int hr;

  factory WorkoutHrSample.fromJson(Map<String, dynamic> json) =>
      _$WorkoutHrSampleFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutHrSampleToJson(this);
}

/// One live workout as `PUT /api/workouts/{clientId}` stores it.
///
/// The phone owns every live value; the server stores the session the phone
/// sends and returns it. Sending the same [clientId] again overwrites the
/// stored workout instead of adding a second one.
@JsonSerializable()
class WorkoutSession {
  const WorkoutSession({
    required this.sportId,
    required this.state,
    required this.startedAt,
    this.id,
    this.sportFamily,
    this.endedAt,
    this.distanceM,
    this.paceSecPerKm,
    this.elapsedSec,
    this.steps,
    this.plan,
    this.events = const <WorkoutSessionEvent>[],
    this.peakHrByRound = const <WorkoutRoundPeak>[],
    this.effort,
    this.laps = const <WorkoutLap>[],
    this.pauses = const <WorkoutPause>[],
    this.gps = const <WorkoutTrackPoint>[],
    this.hrSamples = const <WorkoutHrSample>[],
  });

  /// The server's workout id; null before the first call.
  @JsonKey(includeIfNull: false)
  final String? id;

  /// The phone sport id, for example `run`.
  final String sportId;

  /// The family the sport belongs to.
  @JsonKey(includeIfNull: false)
  final WorkoutSportFamily? sportFamily;
  @JsonKey(fromJson: WorkoutSessionState.fromWire)
  final WorkoutSessionState state;

  /// When the workout started.
  @UtcDateTimeConverter()
  final DateTime startedAt;

  /// When the workout finished; null while it is running.
  @JsonKey(includeIfNull: false)
  @UtcDateTimeConverter()
  final DateTime? endedAt;

  /// Distance including the running lap, in metres.
  @JsonKey(includeIfNull: false)
  final int? distanceM;

  /// The average pace of the workout, in seconds per kilometre.
  @JsonKey(includeIfNull: false)
  final int? paceSecPerKm;

  /// Time the workout ran, pauses excluded.
  @JsonKey(includeIfNull: false)
  final int? elapsedSec;

  /// Steps taken during the workout, not the day's total.
  @JsonKey(includeIfNull: false)
  final int? steps;

  /// The plan the session follows, for the modes that have one.
  @JsonKey(includeIfNull: false)
  final WorkoutSessionPlan? plan;

  /// The sets, reps, rounds and periods marked so far, in order.
  @JsonKey(defaultValue: <WorkoutSessionEvent>[])
  final List<WorkoutSessionEvent> events;

  /// The peak heart rate of each finished round or set, in order.
  @JsonKey(defaultValue: <WorkoutRoundPeak>[])
  final List<WorkoutRoundPeak> peakHrByRound;

  /// The session's effort score.
  @JsonKey(includeIfNull: false)
  final int? effort;

  /// The laps marked, in order.
  @JsonKey(defaultValue: <WorkoutLap>[])
  final List<WorkoutLap> laps;

  /// The pauses, in order.
  @JsonKey(defaultValue: <WorkoutPause>[])
  final List<WorkoutPause> pauses;

  /// The track points, in order.
  @JsonKey(defaultValue: <WorkoutTrackPoint>[])
  final List<WorkoutTrackPoint> gps;

  /// The heart-rate readings the strap gave while the workout recorded, in
  /// order. They are the phone's own copy: the stored workout returns them
  /// inside `gps`, and the request sends them in `samples`.
  @JsonKey(defaultValue: <WorkoutHrSample>[])
  final List<WorkoutHrSample> hrSamples;

  /// A copy with the live fields the phone changes as the workout runs.
  WorkoutSession copyWith({
    String? id,
    WorkoutSessionState? state,
    DateTime? endedAt,
    int? distanceM,
    int? paceSecPerKm,
    int? elapsedSec,
    int? steps,
    WorkoutSessionPlan? plan,
    List<WorkoutSessionEvent>? events,
    List<WorkoutRoundPeak>? peakHrByRound,
    int? effort,
    List<WorkoutLap>? laps,
    List<WorkoutPause>? pauses,
    List<WorkoutTrackPoint>? gps,
    List<WorkoutHrSample>? hrSamples,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      sportId: sportId,
      sportFamily: sportFamily,
      state: state ?? this.state,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceM: distanceM ?? this.distanceM,
      paceSecPerKm: paceSecPerKm ?? this.paceSecPerKm,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      steps: steps ?? this.steps,
      plan: plan ?? this.plan,
      events: events ?? this.events,
      peakHrByRound: peakHrByRound ?? this.peakHrByRound,
      effort: effort ?? this.effort,
      laps: laps ?? this.laps,
      pauses: pauses ?? this.pauses,
      gps: gps ?? this.gps,
      hrSamples: hrSamples ?? this.hrSamples,
    );
  }

  /// The body the phone sends to `PUT /api/workouts/{clientId}`.
  ///
  /// The request names the track points and the heart-rate readings
  /// `samples`, oldest first, and carries the `clientId`; the stored workout
  /// returns them as `gps`. The server's id and the previous body's id are
  /// never sent back.
  Map<String, dynamic> toRequestJson(String clientId) {
    final json = toJson()
      ..remove('id')
      ..remove('hrSamples');
    json['clientId'] = clientId;
    final hrAt = <int, int>{
      for (final sample in hrSamples)
        sample.at.millisecondsSinceEpoch: sample.hr,
    };
    final merged = <int>{};
    final rows = <(DateTime, Map<String, dynamic>)>[];
    for (final point in gps) {
      final row = point.toJson();
      final ts = point.at.millisecondsSinceEpoch;
      final hr = hrAt[ts];
      if (row['hr'] == null && hr != null) {
        row['hr'] = hr;
        merged.add(ts);
      } else if (row['hr'] != null && hr != null) {
        merged.add(ts);
      }
      rows.add((point.at, row));
    }
    for (final sample in hrSamples) {
      if (merged.contains(sample.at.millisecondsSinceEpoch)) continue;
      rows.add((sample.at, sample.toJson()));
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));
    json['samples'] = [for (final row in rows) row.$2];
    json.remove('gps');
    return json;
  }

  factory WorkoutSession.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSessionToJson(this);
}
