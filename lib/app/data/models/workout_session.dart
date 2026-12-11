import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'workout_session.g.dart';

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
    this.endedAt,
    this.distanceM,
    this.paceSecPerKm,
    this.elapsedSec,
    this.steps,
    this.laps = const <WorkoutLap>[],
    this.pauses = const <WorkoutPause>[],
    this.gps = const <WorkoutTrackPoint>[],
  });

  /// The server's workout id; null before the first call.
  @JsonKey(includeIfNull: false)
  final String? id;

  /// The phone sport id, for example `run`.
  final String sportId;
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

  /// The laps marked, in order.
  @JsonKey(defaultValue: <WorkoutLap>[])
  final List<WorkoutLap> laps;

  /// The pauses, in order.
  @JsonKey(defaultValue: <WorkoutPause>[])
  final List<WorkoutPause> pauses;

  /// The track points, in order.
  @JsonKey(defaultValue: <WorkoutTrackPoint>[])
  final List<WorkoutTrackPoint> gps;

  /// A copy with the live fields the phone changes as the workout runs.
  WorkoutSession copyWith({
    WorkoutSessionState? state,
    DateTime? endedAt,
    int? distanceM,
    int? paceSecPerKm,
    int? elapsedSec,
    int? steps,
    List<WorkoutLap>? laps,
    List<WorkoutPause>? pauses,
    List<WorkoutTrackPoint>? gps,
  }) {
    return WorkoutSession(
      id: id,
      sportId: sportId,
      state: state ?? this.state,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceM: distanceM ?? this.distanceM,
      paceSecPerKm: paceSecPerKm ?? this.paceSecPerKm,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      steps: steps ?? this.steps,
      laps: laps ?? this.laps,
      pauses: pauses ?? this.pauses,
      gps: gps ?? this.gps,
    );
  }

  /// The body the phone sends to `PUT /api/workouts/{clientId}`.
  ///
  /// The request names the track points `samples` and carries the `clientId`
  /// and an `events` list; the stored workout returns the points as `gps`.
  /// The server's id and the previous body's id are never sent back.
  Map<String, dynamic> toRequestJson(String clientId) {
    final json = toJson()..remove('id');
    json['clientId'] = clientId;
    json['samples'] = json.remove('gps') ?? const <Object>[];
    json['events'] = const <Object>[];
    return json;
  }

  factory WorkoutSession.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSessionToJson(this);
}
