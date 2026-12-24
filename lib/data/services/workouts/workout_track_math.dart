import 'dart:math' as math;

import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/workout_session.dart';

/// [secPerKm] as seconds per chosen distance unit.
int paceInChosenUnit(int secPerKm) =>
    (secPerKm / distanceInChosenUnit(1)).round();

/// One phone position fix, before the accuracy filter.
class WorkoutPosition {
  const WorkoutPosition({
    required this.at,
    required this.lat,
    required this.lng,
    required this.accuracyM,
  });

  final DateTime at;
  final double lat;
  final double lng;
  final double accuracyM;
}

/// What one position fix did to the live workout's track.
class WorkoutTrackUpdate {
  const WorkoutTrackUpdate({
    required this.valid,
    required this.accuracyM,
    required this.distanceM,
    required this.paceSecPerKm,
    required this.findingGps,
    required this.weakFix,
    required this.moved,
    required this.stillSince,
    required this.point,
  });

  /// False when the fix was ignored: weaker than the accuracy filter, or a
  /// jump no one could make.
  final bool valid;

  /// The newest fix's accuracy, rounded to whole metres.
  final int accuracyM;

  /// The accumulated route distance, in metres.
  final int distanceM;

  /// The running pace in seconds per kilometre, or null without distance.
  final int? paceSecPerKm;

  /// True until the first fix arrives.
  final bool findingGps;

  /// True when the newest fix is weaker than [WorkoutTrackMath.weakAccuracyM].
  final bool weakFix;

  /// True when the fix moved at least [WorkoutTrackMath.movementThresholdM].
  final bool moved;

  /// When movement was last seen.
  final DateTime? stillSince;

  /// The route point to keep, or null for a weak or stationary fix.
  final WorkoutTrackPoint? point;
}

/// The pure rules of live tracking: distance from fixes, the accuracy filter,
/// weak GPS, movement for the still question, pace and the steps estimate.
class WorkoutTrackEngine {
  WorkoutTrackEngine({this.maxSpeedMps = WorkoutTrackMath.maxFootSpeedMps});

  /// The fastest this workout can really move. A fix further away than this
  /// allows is a GPS jump and is ignored.
  final double maxSpeedMps;

  bool _finding = true;
  int? _accuracyM;
  double _distanceM = 0;
  WorkoutPosition? _last;
  DateTime? _stillSince;
  bool _reanchor = false;

  /// The newest ignored jump, and how many fixes in a row agreed with it.
  WorkoutPosition? _jump;
  int _jumpFixes = 0;
  final List<({DateTime at, double distanceM})> _window = [];

  /// True until a fix has arrived.
  bool get findingGps => _finding;

  /// The newest fix's accuracy in whole metres, or null before a fix.
  int? get accuracyM => _accuracyM;

  /// True when the newest fix is weaker than [WorkoutTrackMath.weakAccuracyM].
  bool get weakFix {
    final accuracy = _accuracyM;
    return accuracy != null && accuracy > WorkoutTrackMath.weakAccuracyM;
  }

  /// The accumulated route distance in whole metres.
  int get distanceM => _distanceM.round();

  /// When movement was last seen.
  DateTime? get stillSince => _stillSince;

  /// Rebuilds the engine from a stored workout so tracking continues where it
  /// stopped.
  void restore({
    required List<WorkoutTrackPoint> route,
    required bool findingGps,
    int? accuracyM,
    DateTime? stillSince,
    int? distanceM,
  }) {
    _finding = findingGps;
    _accuracyM = accuracyM;
    _stillSince = stillSince;
    _reanchor = false;
    _window.clear();
    final last = route.isEmpty ? null : route.last;
    if (last == null) {
      _distanceM = 0;
      _last = null;
      return;
    }
    _last = WorkoutPosition(
      at: last.at,
      lat: last.lat,
      lng: last.lng,
      accuracyM: last.accM?.toDouble() ?? 0,
    );
    _distanceM = (last.distanceM ?? distanceM ?? 0).toDouble();
    _window.add((at: last.at, distanceM: _distanceM));
  }

  /// Sets the finding state when permission is denied or later granted.
  void setFinding(bool value) => _finding = value;

  /// Marks movement at [at], for example when a paused workout resumes.
  void markMoved(DateTime at) {
    _stillSince = at;
    _window.clear();
  }

  /// Makes the next good fix only move the position, so the ground covered
  /// during a pause adds no distance.
  void reanchor() => _reanchor = true;

  /// Applies one fix at [elapsedSec] of active workout time.
  WorkoutTrackUpdate add(
    WorkoutPosition position, {
    required int elapsedSec,
    int? hr,
  }) {
    _finding = false;
    final accuracy = position.accuracyM.round();
    _accuracyM = accuracy;
    final rejected =
        position.accuracyM <= 0 ||
        position.accuracyM > WorkoutTrackMath.weakAccuracyM;
    if (rejected) return _ignored(accuracy, elapsedSec, weak: true);
    final previous = _last;
    if (previous != null && !_reanchor) {
      final jump = _jump;
      final delta = _metres(previous, position);
      final atJump = jump != null && _metres(jump, position) < delta;
      if (atJump && _jumpFixes >= WorkoutTrackMath.jumpFixes) {
        // The place held, so the old one was wrong: go on from here without
        // counting the way between them.
        _reanchor = true;
      } else if (delta > _reach(previous, position)) {
        _jump = position;
        _jumpFixes = atJump ? _jumpFixes + 1 : 1;
        return _ignored(accuracy, elapsedSec, weak: false);
      }
    }
    _jump = null;
    _jumpFixes = 0;
    final anchorOnly = _reanchor && previous != null;
    _reanchor = false;
    if (anchorOnly) {
      _last = position;
      _window
        ..clear()
        ..add((at: position.at, distanceM: _distanceM));
      return WorkoutTrackUpdate(
        valid: true,
        accuracyM: accuracy,
        distanceM: distanceM,
        paceSecPerKm: _pace(elapsedSec),
        findingGps: false,
        weakFix: false,
        moved: false,
        stillSince: _stillSince,
        point: WorkoutTrackPoint(
          at: position.at,
          lat: position.lat,
          lng: position.lng,
          accM: accuracy,
          hr: hr,
          distanceM: distanceM,
        ),
      );
    }
    if (previous == null) {
      _last = position;
      _distanceM = 0;
      _stillSince = position.at;
      _window
        ..clear()
        ..add((at: position.at, distanceM: 0));
      return WorkoutTrackUpdate(
        valid: true,
        accuracyM: accuracy,
        distanceM: 0,
        paceSecPerKm: 0,
        findingGps: false,
        weakFix: false,
        moved: true,
        stillSince: _stillSince,
        point: WorkoutTrackPoint(
          at: position.at,
          lat: position.lat,
          lng: position.lng,
          accM: accuracy,
          hr: hr,
          distanceM: 0,
        ),
      );
    }
    final delta = _metres(previous, position);
    final moved = delta >= WorkoutTrackMath.movementThresholdM;
    if (moved) {
      _distanceM += delta;
      _last = position;
      _stillSince = position.at;
      _window.add((at: position.at, distanceM: _distanceM));
      _trimWindow(position.at);
    }
    final pace = _pace(elapsedSec);
    return WorkoutTrackUpdate(
      valid: true,
      accuracyM: accuracy,
      distanceM: distanceM,
      paceSecPerKm: pace,
      findingGps: false,
      weakFix: false,
      moved: moved,
      stillSince: _stillSince,
      point: moved
          ? WorkoutTrackPoint(
              at: position.at,
              lat: position.lat,
              lng: position.lng,
              accM: accuracy,
              hr: hr,
              distanceM: distanceM,
            )
          : null,
    );
  }

  static double _metres(WorkoutPosition a, WorkoutPosition b) =>
      WorkoutTrackMath.haversineM(
        lat1: a.lat,
        lng1: a.lng,
        lat2: b.lat,
        lng2: b.lng,
      );

  /// The furthest [to] can be from [from] at [maxSpeedMps].
  double _reach(WorkoutPosition from, WorkoutPosition to) {
    final seconds = to.at.difference(from.at).inMilliseconds / 1000;
    return maxSpeedMps * math.max(seconds, 1) + from.accuracyM + to.accuracyM;
  }

  WorkoutTrackUpdate _ignored(
    int accuracy,
    int elapsedSec, {
    required bool weak,
  }) => WorkoutTrackUpdate(
    valid: false,
    accuracyM: accuracy,
    distanceM: distanceM,
    paceSecPerKm: _pace(elapsedSec),
    findingGps: false,
    weakFix: weak,
    moved: false,
    stillSince: _stillSince,
    point: null,
  );

  void _trimWindow(DateTime latest) {
    final cutoff = latest.subtract(
      const Duration(seconds: WorkoutTrackMath.paceWindowSec),
    );
    while (_window.length > 2 && _window.first.at.isBefore(cutoff)) {
      _window.removeAt(0);
    }
  }

  int? _pace(int elapsedSec) {
    if (_window.length >= 2) {
      final first = _window.first;
      final last = _window.last;
      final spanMs = last.at.difference(first.at).inMilliseconds;
      final delta = last.distanceM - first.distanceM;
      if (spanMs >= 2000 && delta >= 1) {
        return (spanMs / 1000 * 1000 / delta).round();
      }
    }
    return WorkoutTrackMath.paceSecPerKm(
      distanceM: _distanceM,
      elapsedSec: elapsedSec,
    );
  }
}

/// The steps distance and pace from the pedometer's cumulative step count.
class WorkoutStepCounter {
  WorkoutStepCounter();

  int? _baseline;
  int _offset = 0;
  int _steps = 0;

  int get steps => _steps;

  /// Reloads the steps already recorded for a restored workout.
  void restore(int steps) {
    _offset = math.max(0, steps);
    _steps = _offset;
    _baseline = null;
  }

  /// The next device count resets the baseline, so a pause does not count the
  /// steps taken while paused.
  void resetBaseline() {
    _offset = _steps;
    _baseline = null;
  }

  /// Takes one device count (steps since boot) and returns the workout steps.
  int add(int deviceSteps) {
    final baseline = _baseline;
    if (baseline == null) {
      _baseline = deviceSteps;
      return _steps;
    }
    final delta = deviceSteps - baseline;
    if (delta > 0) {
      final next = _offset + delta;
      if (next > _steps) _steps = next;
    }
    return _steps;
  }
}

abstract final class WorkoutTrackMath {
  WorkoutTrackMath._();

  /// A fix worse than this many metres is weak, so distance and pace come
  /// from steps instead.
  static const int weakAccuracyM = 25;

  /// A fix must move at least this many metres to count as movement.
  static const double movementThresholdM = 1.0;

  /// Fixes in a row at a new place before the route moves there.
  static const int jumpFixes = 5;

  /// The fastest a sport on foot moves, a little above a sprint.
  static const double maxFootSpeedMps = 12;

  /// The fastest a sport on wheels or skis moves.
  static const double maxGlideSpeedMps = 35;

  /// The fastest [sportId] can really move.
  static double maxSpeedMps(String sportId) => switch (sportId) {
    'outdoor_cycling' || 'skiing' => maxGlideSpeedMps,
    _ => maxFootSpeedMps,
  };

  /// The recent seconds the running pace is measured over.
  static const int paceWindowSec = 30;

  /// Average metres one walking or running step covers.
  static const double stepLengthM = 0.78;

  static const double _earthRadiusM = 6371000;

  /// Great-circle distance between two coordinates, in metres.
  static double haversineM({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return _earthRadiusM * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  /// Pace in seconds per kilometre from a distance and active time.
  static int? paceSecPerKm({
    required num distanceM,
    required int elapsedSec,
  }) {
    if (distanceM <= 0 || elapsedSec <= 0) return null;
    return (elapsedSec * 1000 / distanceM).round();
  }

  /// The distance the steps cover at the average stride.
  static int stepsDistanceM(int steps, {double strideM = stepLengthM}) =>
      math.max(0, (math.max(0, steps) * strideM).round());
}
