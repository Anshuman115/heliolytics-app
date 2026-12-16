import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/time_to_recover_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<TimeToRecoverController> _load(RecoveryFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test(
    'the hours-left state draws the window, the done hours and the note',
    () async {
      final controller = await _load(RecoveryFixture.hoursLeft());

      expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.hasWorkout, isTrue);
      expect(controller.hoursLeft, 9);
      expect(controller.windowHours, 22);
      expect(controller.hoursDone, 13);
      expect(controller.readyAt, healthIstOn('2026-12-01', 5, 52));
      expect(controller.recovered, isFalse);
      expect(controller.workoutId, 'act_run');
      expect(controller.note, 'walks are fine');
      expect(controller.sourceWorkout?.title, 'Outdoor Running');
      expect(controller.longestWorkout?.title, 'Outdoor Running');
      expect(controller.savedCopyClock, isNull);
    },
  );

  test('the rows carry each workout\'s own hours at the read moment', () async {
    final controller = await _load(RecoveryFixture.hoursLeft());
    final rows = controller.workoutRows;

    expect(rows, hasLength(3));
    expect(rows.map((row) => row.title), [
      'Outdoor Running',
      'Yoga',
      'Walking',
    ]);
    expect(rows.map((row) => row.windowHours), [22, 4, 2]);
    expect(rows.map((row) => row.hoursLeft), [9, 3, null]);
    expect(rows.map((row) => row.done), [false, false, true]);
    expect(rows.last.isAuto, isTrue);
    expect(rows.first.kind, ActivityKind.workout);
    expect(rows.first.endedAt, healthIst(7, 52));
  });

  test('the rows move on with the clock', () async {
    final controller = await _load(RecoveryFixture.hoursLeft());
    final late = controller.workoutRows;
    expect(late.first.hoursLeft, 9);

    final afterClock = RecoveryFixture.hoursLeft().put(
      clock: () => healthIstOn('2026-12-01', 6, 30),
    );
    await afterClock.load();

    expect(afterClock.workoutRows.every((row) => row.done), isTrue);
    expect(afterClock.workoutRows.map((row) => row.hoursLeft), [
      null,
      null,
      null,
    ]);
  });

  test('the recovered state draws the ready time and the done hours', () async {
    final controller = await _load(RecoveryFixture.recovered());

    expect(controller.pageState, TimeToRecoverPageState.recovered);
    expect(controller.recovered, isTrue);
    expect(controller.hoursLeft, isNull);
    expect(controller.hoursDone, 22);
    expect(controller.windowHours, 22);
    expect(controller.readyAt, healthIstOn('2026-12-01', 5, 52));
    expect(controller.workoutRows, hasLength(3));
    expect(controller.sourceWorkout?.title, 'Outdoor Running');
    expect(controller.note, isNull);
  });

  test('opening the workouts list switches to the per-workout state', () async {
    final controller = await _load(RecoveryFixture.hoursLeft());

    controller.toggleWorkouts();
    expect(controller.showWorkouts.value, isTrue);
    expect(controller.pageState, TimeToRecoverPageState.perWorkout);
    expect(controller.workoutRows, hasLength(3));

    controller.toggleWorkouts();
    expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
  });

  test('the workouts list stays open after the window closed', () async {
    final controller = await _load(RecoveryFixture.recovered());

    controller.toggleWorkouts();

    expect(controller.pageState, TimeToRecoverPageState.perWorkout);
  });

  test('a day with no workout draws the no-workout state', () async {
    final controller = await _load(RecoveryFixture.noWorkout());

    expect(controller.pageState, TimeToRecoverPageState.noWorkout);
    expect(controller.hasWorkout, isFalse);
    expect(controller.hoursLeft, isNull);
    expect(controller.windowHours, isNull);
    expect(controller.hoursDone, isNull);
    expect(controller.workoutRows, isEmpty);
    expect(controller.note, isNull);

    controller.toggleWorkouts();
    expect(controller.pageState, TimeToRecoverPageState.noWorkout);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(RecoveryFixture.failed());

    expect(controller.pageState, TimeToRecoverPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.note, isNull);
  });

  test('a pending request keeps the loading state', () async {
    final controller = RecoveryFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, TimeToRecoverPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(RecoveryFixture.offline());

    expect(controller.pageState, TimeToRecoverPageState.offline);
    expect(controller.hoursLeft, 9);
    expect(controller.note, isNull);
    expect(controller.savedCopyClock, '21:02');
  });

  test('the note shows whenever the server sends it', () async {
    final controller = await _load(RecoveryFixture.hoursLeft());

    controller.summary.value = RecoveryTimeSummary(
      dayKey: healthDayKey,
      recovery: RecoveryTime(
        dayKey: healthDayKey,
        hoursLeft: 6,
        readyAt: healthIstOn('2026-12-01', 5, 52),
        workoutId: 'act_run',
        windowHours: 22,
      ),
      workouts: [recoveryRun()],
    );
    expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
    expect(controller.note, 'walks are fine');

    controller.summary.value = RecoveryTimeSummary(
      dayKey: healthDayKey,
      recovery: RecoveryTime(
        dayKey: healthDayKey,
        hoursLeft: 5,
        readyAt: healthIstOn('2026-12-01', 5, 52),
        workoutId: 'act_run',
        windowHours: 22,
      ),
      workouts: [recoveryRun()],
    );
    expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
    expect(controller.note, 'walks are fine');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(RecoveryFixture.notesFail());

    expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
    expect(controller.note, isNull);
  });

  test('retry after a failure reads the day again', () async {
    final fixture = RecoveryFixture.failed();
    final controller = await _load(fixture);
    expect(controller.pageState, TimeToRecoverPageState.failed);

    when(
      () => fixture.summaryService.fetchDay(any()),
    ).thenAnswer((_) async => openPencilRecoveryHoursLeft());

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, TimeToRecoverPageState.hoursLeft);
    expect(controller.hoursLeft, 9);
  });

  test('a slow first read never replaces the newer one', () async {
    final fixture = RecoveryFixture.hoursLeft();
    final controller = fixture.put();
    final slow = Completer<RecoveryTimeSummary>();
    var reads = 0;
    when(() => fixture.summaryService.fetchDay(any())).thenAnswer((_) {
      reads++;
      return reads == 1 ? slow.future : Future.value(openPencilRecoveryDone());
    });
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async =>
          healthNotes(null, slot: TimeToRecoverController.hoursLeftSlot),
    );

    final staleLoad = controller.load();
    final freshLoad = controller.load();
    await freshLoad;
    slow.complete(openPencilRecoveryHoursLeft());
    await staleLoad;

    expect(controller.pageState, TimeToRecoverPageState.recovered);
    expect(controller.recovered, isTrue);
    expect(controller.hoursDone, 22);
    expect(controller.status.value, LoadStatus.ready);
  });
}
