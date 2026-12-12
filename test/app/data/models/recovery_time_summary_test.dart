import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';

const _dayKey = '2026-12-06';

ActivityMetric _workout({
  required DateTime endedAt,
  String? id = 'act_01J',
  String sportName = 'Outdoor Running',
  ActivityKind kind = ActivityKind.workout,
}) => ActivityMetric(
  kind: kind,
  dayKey: _dayKey,
  startedAt: endedAt.subtract(const Duration(hours: 1)),
  endedAt: endedAt,
  durationSec: 3600,
  sportType: 1,
  sportName: sportName,
  hasDetail: true,
  id: id,
);

void main() {
  group('RecoveryWorkout', () {
    test('the window runs from the workout end for its recovery hours', () {
      final workout = RecoveryWorkout.fromActivity(
        _workout(endedAt: DateTime.utc(2026, 12, 6, 2, 22, 18)),
        recoveryHours: 18,
      );

      expect(workout.title, 'Outdoor Running');
      expect(workout.readyAt, DateTime.utc(2026, 12, 6, 20, 22, 18));
      expect(workout.windowHours, 18);
      expect(workout.isAuto, isFalse);
    });

    test('hours left round up and stop at the window close', () {
      final workout = RecoveryWorkout(
        kind: ActivityKind.workout,
        title: 'Outdoor Running',
        endedAt: DateTime.utc(2025, 11, 30, 2, 22),
        recoveryHours: 22,
      );

      expect(workout.hoursLeftAt(DateTime.utc(2025, 11, 30, 15, 30)), 9);
      expect(workout.hoursLeftAt(DateTime.utc(2025, 12, 1, 0, 22)), isNull);
      expect(workout.doneAt(DateTime.utc(2025, 12, 1, 0, 22)), isTrue);
      expect(workout.doneAt(DateTime.utc(2025, 11, 30, 15, 30)), isFalse);
    });

    test('an auto-detected activity draws as auto', () {
      final workout = RecoveryWorkout.fromActivity(
        _workout(
          endedAt: DateTime.utc(2026, 12, 6, 13, 10),
          kind: ActivityKind.auto,
        ),
        recoveryHours: 2,
      );

      expect(workout.isAuto, isTrue);
      expect(workout.windowHours, 2);
    });
  });

  group('RecoveryTimeSummary', () {
    test('reads the served window and counts the hours done', () {
      final summary = RecoveryTimeSummary(
        dayKey: _dayKey,
        recovery: RecoveryTime(
          dayKey: _dayKey,
          hoursLeft: 9,
          readyAt: DateTime.utc(2026, 12, 6, 0, 22),
          workoutId: 'act_01J',
          windowHours: 22,
          recovered: false,
        ),
      );

      expect(summary.hasWorkout, isTrue);
      expect(summary.recovered, isFalse);
      expect(summary.windowHours, 22);
      expect(summary.hoursDone, 13);
      expect(summary.windowEnd, DateTime.utc(2026, 12, 6, 0, 22));
    });

    test('a recovered day has the whole window done', () {
      final summary = RecoveryTimeSummary(
        dayKey: _dayKey,
        recovery: RecoveryTime(
          dayKey: _dayKey,
          hoursLeft: 0,
          readyAt: DateTime.utc(2026, 12, 6, 0, 22),
          workoutId: 'act_01J',
          windowHours: 22,
          recovered: true,
        ),
      );

      expect(summary.recovered, isTrue);
      expect(summary.hoursDone, 22);
    });

    test('a day without a workout has no window and no source', () {
      const summary = RecoveryTimeSummary(
        dayKey: _dayKey,
        recovery: RecoveryTime(dayKey: _dayKey),
      );

      expect(summary.hasWorkout, isFalse);
      expect(summary.windowHours, isNull);
      expect(summary.hoursDone, isNull);
      expect(summary.windowEnd, isNull);
      expect(summary.sourceWorkout, isNull);
      expect(summary.workouts, isEmpty);
    });

    test('the window length falls back to the source workout', () {
      final summary = RecoveryTimeSummary(
        dayKey: _dayKey,
        recovery: const RecoveryTime(
          dayKey: _dayKey,
          hoursLeft: 4,
          workoutId: 'act_01J',
          recovered: false,
        ),
        sourceWorkout: RecoveryWorkout(
          kind: ActivityKind.workout,
          title: 'Outdoor Running',
          endedAt: DateTime.utc(2026, 12, 5, 2, 22),
          recoveryHours: 22,
        ),
      );

      expect(summary.windowHours, 22);
      expect(summary.hoursDone, 18);
    });

    test('the longest listed window is the one the day follows', () {
      final summary = RecoveryTimeSummary(
        dayKey: _dayKey,
        recovery: const RecoveryTime(dayKey: _dayKey),
        workouts: [
          RecoveryWorkout(
            kind: ActivityKind.workout,
            title: 'Outdoor Running',
            endedAt: DateTime.utc(2026, 12, 5, 2, 22),
            recoveryHours: 22,
          ),
          RecoveryWorkout(
            kind: ActivityKind.workout,
            title: 'Yoga',
            endedAt: DateTime.utc(2026, 12, 5, 14, 45),
            recoveryHours: 4,
          ),
          RecoveryWorkout(
            kind: ActivityKind.auto,
            title: 'Walking',
            endedAt: DateTime.utc(2026, 12, 5, 13, 10),
            recoveryHours: 2,
          ),
        ],
      );

      expect(summary.longestWorkout?.title, 'Outdoor Running');
      expect(summary.longestWorkout?.windowHours, 22);
    });
  });
}
