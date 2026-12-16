import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/sport.dart';

part 'workout_setup.g.dart';

/// The goal a distance sport's Ready screen offers.
enum DistanceGoal { none, distance, time, zone, intervals }

/// Whether a strength session counts anything or follows a set plan.
enum StrengthMode { open, plan }

/// How a HIIT session runs.
enum HiitMode { free, timed, everyMinute }

/// The round timing a timed HIIT session starts from.
enum HiitPreset { tabata, fortyTwenty, custom }

/// Whether a game session is free or split into periods.
enum GameMode { free, periods }

/// How a game session is divided.
enum PeriodSplit { halves, quarters, periods }

/// The mode a mind and body session runs in.
enum MindBodyMode { open, time }

/// Everything the Ready screen lets the user set for one sport.
///
/// A sport keeps its last setup on the phone, so the screen opens on the
/// values the user left there. Values for a mode the user is not in are still
/// kept, so switching between goals does not lose them.
@JsonSerializable()
class WorkoutSetup {
  const WorkoutSetup({
    this.goal = DistanceGoal.none,
    this.distanceM,
    this.timeSec,
    this.zoneLow,
    this.zoneHigh,
    this.intervalReps,
    this.intervalRepDistanceM,
    this.intervalRepSec,
    this.intervalRestSec,
    this.strengthMode = StrengthMode.open,
    this.strengthSets,
    this.strengthRestSec,
    this.trackSets = false,
    this.logReps = false,
    this.endRestEarly = false,
    this.hiitMode = HiitMode.free,
    this.hiitRounds,
    this.hiitWorkSec,
    this.hiitRestSec,
    this.hiitPreset,
    this.warmUp = false,
    this.gameMode = GameMode.free,
    this.gameSplit,
    this.periodMin,
    this.breakMin,
    this.mindMode = MindBodyMode.open,
    this.mindTimeSec,
    this.quietStrap = false,
    this.outdoor = false,
    this.askToEnd = false,
  });

  /// The distance goal the user picked.
  final DistanceGoal goal;

  /// The distance goal in metres, when [goal] is [DistanceGoal.distance].
  final int? distanceM;

  /// The distance goal in metres, or null when the setup has no distance goal.
  int? get distanceGoalM => goal == DistanceGoal.distance ? distanceM : null;

  /// The time goal in seconds, when [goal] is [DistanceGoal.time].
  final int? timeSec;

  /// The lowest zone of a zone goal, 1 to 5.
  final int? zoneLow;

  /// The highest zone of a zone goal, 1 to 5.
  final int? zoneHigh;

  /// Reps in an interval plan.
  final int? intervalReps;

  /// The distance of each rep in metres, when reps are measured by distance.
  final int? intervalRepDistanceM;

  /// The time of each rep in seconds, when reps are measured by time.
  final int? intervalRepSec;

  /// Rest after each rep in seconds.
  final int? intervalRestSec;

  /// The strength goal the user picked.
  final StrengthMode strengthMode;

  /// Sets in a strength plan.
  final int? strengthSets;

  /// Rest between strength sets in seconds.
  final int? strengthRestSec;

  /// Whether the session counts sets.
  final bool trackSets;

  /// Whether the session asks for reps and weight after each set.
  final bool logReps;

  /// Whether a rest ends as soon as heart rate drops far enough.
  final bool endRestEarly;

  /// The HIIT goal the user picked.
  final HiitMode hiitMode;

  /// Rounds in a HIIT session.
  final int? hiitRounds;

  /// Work time of each HIIT round in seconds.
  final int? hiitWorkSec;

  /// Rest time between HIIT rounds in seconds.
  final int? hiitRestSec;

  /// The round timing preset a timed HIIT session starts from.
  final HiitPreset? hiitPreset;

  /// Whether the session waits through a warm up before the rounds start.
  final bool warmUp;

  /// The game goal the user picked.
  final GameMode gameMode;

  /// How a game session is divided.
  final PeriodSplit? gameSplit;

  /// Length of each game period in minutes.
  final int? periodMin;

  /// Break between game periods in minutes.
  final int? breakMin;

  /// The mind and body mode the user picked.
  final MindBodyMode mindMode;

  /// The mind and body time goal in seconds, when [mindMode] is
  /// [MindBodyMode.time].
  final int? mindTimeSec;

  /// Whether the strap only buzzes at the end of a mind and body session.
  final bool quietStrap;

  /// Whether the session uses the phone's route and GPS distance.
  final bool outdoor;

  /// Whether the session offers to end when the user stops moving.
  final bool askToEnd;

  static const Object _unset = Object();

  /// A copy with the given values replaced. Nullable fields keep their value
  /// unless a null is passed explicitly through the matching argument.
  WorkoutSetup copyWith({
    DistanceGoal? goal,
    Object? distanceM = _unset,
    Object? timeSec = _unset,
    Object? zoneLow = _unset,
    Object? zoneHigh = _unset,
    Object? intervalReps = _unset,
    Object? intervalRepDistanceM = _unset,
    Object? intervalRepSec = _unset,
    Object? intervalRestSec = _unset,
    StrengthMode? strengthMode,
    Object? strengthSets = _unset,
    Object? strengthRestSec = _unset,
    bool? trackSets,
    bool? logReps,
    bool? endRestEarly,
    HiitMode? hiitMode,
    Object? hiitRounds = _unset,
    Object? hiitWorkSec = _unset,
    Object? hiitRestSec = _unset,
    Object? hiitPreset = _unset,
    bool? warmUp,
    GameMode? gameMode,
    Object? gameSplit = _unset,
    Object? periodMin = _unset,
    Object? breakMin = _unset,
    MindBodyMode? mindMode,
    Object? mindTimeSec = _unset,
    bool? quietStrap,
    bool? outdoor,
    bool? askToEnd,
  }) {
    return WorkoutSetup(
      goal: goal ?? this.goal,
      distanceM: identical(distanceM, _unset)
          ? this.distanceM
          : distanceM as int?,
      timeSec: identical(timeSec, _unset) ? this.timeSec : timeSec as int?,
      zoneLow: identical(zoneLow, _unset) ? this.zoneLow : zoneLow as int?,
      zoneHigh: identical(zoneHigh, _unset) ? this.zoneHigh : zoneHigh as int?,
      intervalReps: identical(intervalReps, _unset)
          ? this.intervalReps
          : intervalReps as int?,
      intervalRepDistanceM: identical(intervalRepDistanceM, _unset)
          ? this.intervalRepDistanceM
          : intervalRepDistanceM as int?,
      intervalRepSec: identical(intervalRepSec, _unset)
          ? this.intervalRepSec
          : intervalRepSec as int?,
      intervalRestSec: identical(intervalRestSec, _unset)
          ? this.intervalRestSec
          : intervalRestSec as int?,
      strengthMode: strengthMode ?? this.strengthMode,
      strengthSets: identical(strengthSets, _unset)
          ? this.strengthSets
          : strengthSets as int?,
      strengthRestSec: identical(strengthRestSec, _unset)
          ? this.strengthRestSec
          : strengthRestSec as int?,
      trackSets: trackSets ?? this.trackSets,
      logReps: logReps ?? this.logReps,
      endRestEarly: endRestEarly ?? this.endRestEarly,
      hiitMode: hiitMode ?? this.hiitMode,
      hiitRounds: identical(hiitRounds, _unset)
          ? this.hiitRounds
          : hiitRounds as int?,
      hiitWorkSec: identical(hiitWorkSec, _unset)
          ? this.hiitWorkSec
          : hiitWorkSec as int?,
      hiitRestSec: identical(hiitRestSec, _unset)
          ? this.hiitRestSec
          : hiitRestSec as int?,
      hiitPreset: identical(hiitPreset, _unset)
          ? this.hiitPreset
          : hiitPreset as HiitPreset?,
      warmUp: warmUp ?? this.warmUp,
      gameMode: gameMode ?? this.gameMode,
      gameSplit: identical(gameSplit, _unset)
          ? this.gameSplit
          : gameSplit as PeriodSplit?,
      periodMin: identical(periodMin, _unset)
          ? this.periodMin
          : periodMin as int?,
      breakMin: identical(breakMin, _unset) ? this.breakMin : breakMin as int?,
      mindMode: mindMode ?? this.mindMode,
      mindTimeSec: identical(mindTimeSec, _unset)
          ? this.mindTimeSec
          : mindTimeSec as int?,
      quietStrap: quietStrap ?? this.quietStrap,
      outdoor: outdoor ?? this.outdoor,
      askToEnd: askToEnd ?? this.askToEnd,
    );
  }

  /// The setup OpenPencil draws for [sport]'s family, with this sport's own values
  /// where OpenPencil draws different ones for it.
  factory WorkoutSetup.defaultsFor(Sport sport) {
    switch (sport.family) {
      case SportFamily.distance:
        return const WorkoutSetup(
          goal: DistanceGoal.distance,
          distanceM: 5000,
          zoneLow: 2,
          zoneHigh: 3,
          intervalReps: 6,
          intervalRepDistanceM: 400,
          intervalRestSec: 90,
          outdoor: true,
          askToEnd: true,
        );
      case SportFamily.indoorCardio:
        return const WorkoutSetup(
          goal: DistanceGoal.time,
          timeSec: 1800,
          askToEnd: true,
        );
      case SportFamily.strengthIntervals:
        if (sport.id == 'hiit') {
          return const WorkoutSetup(
            hiitMode: HiitMode.timed,
            hiitPreset: HiitPreset.tabata,
            hiitRounds: 8,
            hiitWorkSec: 20,
            hiitRestSec: 10,
            warmUp: true,
          );
        }
        return const WorkoutSetup(
          strengthMode: StrengthMode.plan,
          strengthSets: 4,
          strengthRestSec: 90,
          trackSets: true,
          logReps: true,
        );
      case SportFamily.mindBody:
        return const WorkoutSetup(
          mindMode: MindBodyMode.time,
          mindTimeSec: 1200,
          quietStrap: true,
        );
      case SportFamily.games:
        return const WorkoutSetup(
          gameMode: GameMode.periods,
          gameSplit: PeriodSplit.halves,
          periodMin: 45,
          breakMin: 15,
        );
      case SportFamily.other:
        return const WorkoutSetup(goal: DistanceGoal.time, timeSec: 1800);
    }
  }

  factory WorkoutSetup.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSetupFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSetupToJson(this);
}
