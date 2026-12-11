import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';

/// The Time to recover row: the served window plus the day's workouts and
/// their own windows.
///
/// The route serves one window for the day; the per-workout rows come from
/// `GET /api/activities` and each workout's `GET /api/activities/{id}`, whose
/// `recoveryHours` is that workout's window length. The reads run in that
/// order and every one of them rethrows on failure, so a partly filled
/// summary never reaches the screen. Retry runs the whole composition again;
/// a second call shares no state with the first.
class RecoveryTimeSummaryService {
  RecoveryTimeSummaryService({
    required RecoveryTimeService recoveryTime,
    required ActivitiesService activities,
  }) : _recoveryTime = recoveryTime,
       _activities = activities;

  final RecoveryTimeService _recoveryTime;
  final ActivitiesService _activities;

  /// The most workouts the row lists.
  static const int workoutCount = 3;

  Future<RecoveryTimeSummary> fetchDay(
    String dayKey, {
    int workouts = workoutCount,
  }) async {
    final reads = await Future.wait<Object?>([
      _recoveryTime.fetchDay(dayKey),
      _activities.fetchRange(dayKey, dayKey),
    ], eagerError: true);
    final recovery = reads[0] as RecoveryTime;
    final listed =
        (reads[1] as List<ActivityMetric>)
            .where((activity) => activity.kind == ActivityKind.workout)
            .toList()
          ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    final newest = listed.take(workouts).toList();

    final details = await Future.wait<Object?>([
      for (final activity in newest)
        if (activity.id != null) _activities.fetchDetail(activity.id!),
    ], eagerError: true);

    final rows = <RecoveryWorkout>[];
    final byId = <String, RecoveryWorkout>{};
    var detailIndex = 0;
    for (final activity in newest) {
      final id = activity.id;
      if (id == null) continue;
      final detail = details[detailIndex++] as ActivityDetail;
      // The served window is the setting workout's own window, so it wins
      // over the detail's value for that row.
      final hours = id == recovery.workoutId
          ? recovery.windowHours ?? detail.recoveryHours
          : detail.recoveryHours;
      if (hours == null) continue;
      final row = RecoveryWorkout.fromActivity(activity, recoveryHours: hours);
      rows.add(row);
      byId[id] = row;
    }

    return RecoveryTimeSummary(
      dayKey: dayKey,
      recovery: recovery,
      workouts: rows,
      sourceWorkout: await _sourceWorkout(recovery, byId),
    );
  }

  /// The workout behind the served values: its listed row when the day holds
  /// one, otherwise its own detail read, which a workout that ended the day
  /// before needs.
  Future<RecoveryWorkout?> _sourceWorkout(
    RecoveryTime recovery,
    Map<String, RecoveryWorkout> rows,
  ) async {
    final id = recovery.workoutId;
    if (id == null) return null;
    final listed = rows[id];
    if (listed != null) return listed;
    final detail = await _activities.fetchDetail(id);
    final hours = recovery.windowHours ?? detail.recoveryHours;
    if (hours == null) return null;
    return RecoveryWorkout(
      id: id,
      kind: detail.kind,
      title: detail.title,
      endedAt: detail.endedAt,
      recoveryHours: hours,
    );
  }
}
