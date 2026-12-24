import 'package:heliolytics/data/models/workout_session.dart';

/// One workout the strap should follow, kept until the strap has ended it.
class StrapWorkoutPlan {
  StrapWorkoutPlan({
    required this.clientId,
    required this.sport,
    required this.startSec,
    this.wanted = WorkoutSessionState.recording,
    this.activeSec = 0,
    this.asked = false,
    this.strapStartSec,
    this.onStrap,
  });

  factory StrapWorkoutPlan.fromJson(Map<String, dynamic> json) =>
      StrapWorkoutPlan(
        clientId: json['clientId'] as String,
        sport: json['sport'] as int,
        startSec: json['startSec'] as int,
        wanted: WorkoutSessionState.values.byName(json['wanted'] as String),
        activeSec: json['activeSec'] as int,
        asked: json['asked'] as bool,
        strapStartSec: json['strapStartSec'] as int?,
        onStrap: json['onStrap'] == null
            ? null
            : WorkoutSessionState.values.byName(json['onStrap'] as String),
      );

  final String clientId;
  final int sport;
  final int startSec;

  /// What the phone's workout is doing, and its active seconds at that moment.
  WorkoutSessionState wanted;
  int activeSec;

  /// True once a start was sent, so the strap may be running it.
  bool asked;

  /// The start the strap reports for it.
  int? strapStartSec;

  /// What the strap last confirmed; null before it confirmed the start.
  WorkoutSessionState? onStrap;

  bool get ended => wanted == WorkoutSessionState.finished;

  bool get settled => onStrap == wanted;

  bool owns({required int startSec, required int sport}) =>
      asked &&
      (strapStartSec == null
          ? sport == this.sport && startSec >= this.startSec - 2
          : startSec == strapStartSec);

  Map<String, dynamic> toJson() => {
    'clientId': clientId,
    'sport': sport,
    'startSec': startSec,
    'wanted': wanted.name,
    'activeSec': activeSec,
    'asked': asked,
    'strapStartSec': strapStartSec,
    'onStrap': onStrap?.name,
  };
}
