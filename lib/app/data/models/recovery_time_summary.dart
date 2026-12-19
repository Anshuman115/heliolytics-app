import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';

/// One workout's own recovery window: it starts at the workout end and runs
/// for the workout's recovery hours.
class RecoveryWorkout {
  const RecoveryWorkout({
    required this.kind,
    required this.title,
    required this.endedAt,
    required this.recoveryHours,
    this.id,
  });

  /// Makes the row from a listed activity and its detail's recovery hours.
  factory RecoveryWorkout.fromActivity(
    ActivityMetric activity, {
    required int recoveryHours,
  }) => RecoveryWorkout(
    id: activity.id,
    kind: activity.kind,
    title: activity.title,
    endedAt: activity.endedAt,
    recoveryHours: recoveryHours,
  );

  /// The server's row id, when the list route serves one.
  final String? id;
  final ActivityKind kind;
  final String title;

  /// The instant the workout ended, in UTC.
  final DateTime endedAt;

  /// Hours the workout needs to recover.
  final int recoveryHours;

  /// True for an activity the strap detected on its own.
  bool get isAuto => kind == ActivityKind.auto;

  /// The instant the window closes.
  DateTime get readyAt => endedAt.add(Duration(hours: recoveryHours));

  /// The window's length in hours, which is the workout's recovery hours.
  int get windowHours => recoveryHours;

  /// Hours still needed at [now], rounded up to the next whole hour; null once
  /// the window closed. A row shows the rounded hours, or Done when null.
  int? hoursLeftAt(DateTime now) {
    final left = readyAt.difference(now);
    if (left <= Duration.zero) return null;
    return (left.inMinutes / 60).ceil();
  }

  /// True when the window is closed at [now], which the row draws as Done.
  bool doneAt(DateTime now) => !readyAt.isAfter(now);
}

/// `GET /api/recovery-time` plus the workouts of its day, for the Time to
/// recover row.
///
/// The route carries the window that counts and the day's listed workouts
/// carry their own windows. The detail reads that fill [workouts] come from
/// `GET /api/activities` and `GET /api/activities/{id}`.
class RecoveryTimeSummary {
  const RecoveryTimeSummary({
    required this.dayKey,
    required this.recovery,
    this.workouts = const <RecoveryWorkout>[],
    this.sourceWorkout,
  });

  /// The Asia/Kolkata day the values are read for.
  final String dayKey;

  /// The served recovery for the day.
  final RecoveryTime recovery;

  /// The day's newest workouts, newest first, each with its own window.
  final List<RecoveryWorkout> workouts;

  /// The workout behind the served values, when the day's list does not hold
  /// it.
  final RecoveryWorkout? sourceWorkout;

  /// Hours of recovery left now.
  int? get hoursLeft => recovery.hoursLeft;

  /// The instant the recovery is complete.
  DateTime? get readyAt => recovery.readyAt;

  /// The workout whose recovery sets the current value.
  String? get workoutId => recovery.workoutId;

  /// True when the newest workout no longer needs recovery time.
  bool get recovered => recovery.recovered ?? false;

  /// True when a workout sets a recovery value.
  bool get hasWorkout => recovery.workoutId != null || recovery.readyAt != null;

  /// The instant the window closes: the ready time, which is the close time
  /// once the recovery is done.
  DateTime? get windowEnd => readyAt;

  /// The window's length in hours: the served length, or the source workout's
  /// recovery hours when the server leaves it out.
  int? get windowHours => recovery.windowHours ?? sourceWorkout?.windowHours;

  /// Hours of the window already used; null when the served values give no
  /// length.
  int? get hoursDone {
    final window = windowHours;
    if (window == null) return null;
    if (recovered) return window;
    final left = hoursLeft;
    return left == null ? null : window - left;
  }

  /// The window length of workout [id]: the served window when it sets the
  /// recovery, else its listed row or the source workout's. Null when the
  /// summary does not know the workout.
  int? windowHoursFor(String id) {
    if (recovery.workoutId == id && recovery.windowHours != null) {
      return recovery.windowHours;
    }
    for (final workout in workouts) {
      if (workout.id == id) return workout.windowHours;
    }
    final source = sourceWorkout;
    return source != null && source.id == id ? source.windowHours : null;
  }

  /// The longest of the listed windows, which sets the day's recovery.
  RecoveryWorkout? get longestWorkout {
    RecoveryWorkout? longest;
    for (final workout in workouts) {
      if (longest == null || workout.windowHours > longest.windowHours) {
        longest = workout;
      }
    }
    return longest;
  }
}

/// The recovery hours a workout page shows: the served window from [summary]
/// when it knows workout [id], else the detail's own [detailHours]. Both the
/// Activity and Workout summary pages read it, so they never disagree.
int? recoveryHoursFor({
  required String? id,
  required int? detailHours,
  RecoveryTimeSummary? summary,
}) {
  final window = id == null ? null : summary?.windowHoursFor(id);
  return window ?? detailHours;
}
