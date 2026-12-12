import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';

const _dayKey = '2026-12-06';

class _MockRecoveryTime extends Mock implements RecoveryTimeService {}

class _MockActivities extends Mock implements ActivitiesService {}

ActivityMetric _activity({
  required String id,
  required DateTime endedAt,
  ActivityKind kind = ActivityKind.workout,
}) => ActivityMetric(
  kind: kind,
  dayKey: _dayKey,
  startedAt: endedAt.subtract(const Duration(hours: 1)),
  endedAt: endedAt,
  durationSec: 3600,
  sportType: 1,
  sportName: 'Outdoor Running',
  hasDetail: true,
  id: id,
);

ActivityDetail _detail({
  required String id,
  required DateTime endedAt,
  int? recoveryHours = 18,
}) => ActivityDetail(
  id: id,
  kind: ActivityKind.workout,
  dayKey: _dayKey,
  startedAt: endedAt.subtract(const Duration(hours: 1)),
  endedAt: endedAt,
  durationSec: 3600,
  sportType: 1,
  sportName: 'Outdoor Running',
  hasDetail: true,
  recoveryHours: recoveryHours,
);

void main() {
  late _MockRecoveryTime recoveryTime;
  late _MockActivities activities;
  late RecoveryTimeSummaryService service;

  setUpAll(() {
    registerFallbackValue(DateTime.utc(2026));
  });

  setUp(() {
    recoveryTime = _MockRecoveryTime();
    activities = _MockActivities();
    service = RecoveryTimeSummaryService(
      recoveryTime: recoveryTime,
      activities: activities,
    );
  });

  test('lists the day\'s newest workouts, each with its own window', () async {
    when(() => recoveryTime.fetchDay(_dayKey)).thenAnswer(
      (_) async => RecoveryTime(
        dayKey: _dayKey,
        hoursLeft: 9,
        readyAt: DateTime.utc(2026, 12, 6, 0, 22),
        workoutId: 'act_run',
        windowHours: 22,
        recovered: false,
      ),
    );
    when(() => activities.fetchRange(_dayKey, _dayKey)).thenAnswer(
      (_) async => [
        _activity(id: 'act_yoga', endedAt: DateTime.utc(2026, 12, 5, 14, 45)),
        _activity(id: 'act_run', endedAt: DateTime.utc(2026, 12, 5, 2, 22)),
        _activity(
          id: 'act_walk',
          endedAt: DateTime.utc(2026, 12, 5, 13, 10),
          kind: ActivityKind.auto,
        ),
      ],
    );
    when(() => activities.fetchDetail('act_run')).thenAnswer(
      (_) async =>
          _detail(id: 'act_run', endedAt: DateTime.utc(2026, 12, 5, 2, 22)),
    );
    when(() => activities.fetchDetail('act_yoga')).thenAnswer(
      (_) async => _detail(
        id: 'act_yoga',
        endedAt: DateTime.utc(2026, 12, 5, 14, 45),
        recoveryHours: 4,
      ),
    );

    final summary = await service.fetchDay(_dayKey);

    expect(summary.hoursLeft, 9);
    expect(summary.windowHours, 22);
    expect(summary.hoursDone, 13);
    expect(summary.recovered, isFalse);
    expect(summary.workouts.map((w) => w.id), ['act_yoga', 'act_run']);
    expect(summary.workouts.first.windowHours, 4);
    expect(summary.workouts.first.readyAt, DateTime.utc(2026, 12, 5, 18, 45));
    expect(summary.workouts[1].windowHours, 22);
    expect(summary.sourceWorkout?.id, 'act_run');
    expect(summary.longestWorkout?.id, 'act_run');
    verifyNever(() => activities.fetchDetail('act_walk'));
  });

  test('a day without a workout reads no detail', () async {
    when(
      () => recoveryTime.fetchDay(_dayKey),
    ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
    when(
      () => activities.fetchRange(_dayKey, _dayKey),
    ).thenAnswer((_) async => []);

    final summary = await service.fetchDay(_dayKey);

    expect(summary.hasWorkout, isFalse);
    expect(summary.workouts, isEmpty);
    expect(summary.sourceWorkout, isNull);
    verifyNever(() => activities.fetchDetail(any()));
  });

  test('an activity without an id is skipped', () async {
    when(
      () => recoveryTime.fetchDay(_dayKey),
    ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
    when(() => activities.fetchRange(_dayKey, _dayKey)).thenAnswer(
      (_) async => [
        ActivityMetric(
          kind: ActivityKind.workout,
          dayKey: _dayKey,
          startedAt: DateTime.utc(2026, 12, 5, 1, 22),
          endedAt: DateTime.utc(2026, 12, 5, 2, 22),
          durationSec: 3600,
          sportType: 1,
          sportName: 'Outdoor Running',
          hasDetail: false,
        ),
      ],
    );

    final summary = await service.fetchDay(_dayKey);

    expect(summary.workouts, isEmpty);
    verifyNever(() => activities.fetchDetail(any()));
  });

  test('a workout with no recovery hours is left out of the list', () async {
    when(
      () => recoveryTime.fetchDay(_dayKey),
    ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
    when(() => activities.fetchRange(_dayKey, _dayKey)).thenAnswer(
      (_) async => [
        _activity(id: 'act_run', endedAt: DateTime.utc(2026, 12, 5, 2, 22)),
      ],
    );
    when(() => activities.fetchDetail('act_run')).thenAnswer(
      (_) async => _detail(
        id: 'act_run',
        endedAt: DateTime.utc(2026, 12, 5, 2, 22),
        recoveryHours: null,
      ),
    );

    final summary = await service.fetchDay(_dayKey);

    expect(summary.workouts, isEmpty);
  });

  test('the workout behind the values is read when the day lacks it', () async {
    when(() => recoveryTime.fetchDay(_dayKey)).thenAnswer(
      (_) async => RecoveryTime(
        dayKey: _dayKey,
        hoursLeft: 2,
        readyAt: DateTime.utc(2026, 12, 7, 1),
        workoutId: 'act_yesterday',
        recovered: false,
      ),
    );
    when(
      () => activities.fetchRange(_dayKey, _dayKey),
    ).thenAnswer((_) async => []);
    when(() => activities.fetchDetail('act_yesterday')).thenAnswer(
      (_) async => _detail(
        id: 'act_yesterday',
        endedAt: DateTime.utc(2026, 12, 6, 3),
        recoveryHours: 22,
      ),
    );

    final summary = await service.fetchDay(_dayKey);

    expect(summary.sourceWorkout?.id, 'act_yesterday');
    expect(summary.workouts, isEmpty);
    expect(summary.windowHours, 22);
  });

  test('lists at most the requested number of workouts', () async {
    when(
      () => recoveryTime.fetchDay(_dayKey),
    ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
    when(() => activities.fetchRange(_dayKey, _dayKey)).thenAnswer(
      (_) async => [
        for (var hour = 1; hour <= 5; hour++)
          _activity(id: 'act_$hour', endedAt: DateTime.utc(2026, 12, 5, hour)),
      ],
    );
    for (var hour = 5; hour >= 3; hour--) {
      when(() => activities.fetchDetail('act_$hour')).thenAnswer(
        (_) async =>
            _detail(id: 'act_$hour', endedAt: DateTime.utc(2026, 12, 5, hour)),
      );
    }

    final summary = await service.fetchDay(_dayKey);

    expect(summary.workouts.map((w) => w.id), ['act_5', 'act_4', 'act_3']);
    verifyNever(() => activities.fetchDetail('act_2'));
  });

  test('a failed summary read fails the whole row', () async {
    when(() => recoveryTime.fetchDay(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/recovery-time',
      ),
    );
    when(
      () => activities.fetchRange(_dayKey, _dayKey),
    ).thenAnswer((_) async => []);

    await expectLater(
      service.fetchDay(_dayKey),
      throwsA(
        isA<ApiException>().having(
          (e) => e.type,
          'type',
          ApiFailureType.serverError,
        ),
      ),
    );
  });

  test('a failed workout detail fails the whole row', () async {
    when(
      () => recoveryTime.fetchDay(_dayKey),
    ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
    when(() => activities.fetchRange(_dayKey, _dayKey)).thenAnswer(
      (_) async => [
        _activity(id: 'act_run', endedAt: DateTime.utc(2026, 12, 5, 2, 22)),
      ],
    );
    when(() => activities.fetchDetail('act_run')).thenThrow(
      const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/activities/act_run',
      ),
    );

    await expectLater(service.fetchDay(_dayKey), throwsA(isA<ApiException>()));
  });
}
