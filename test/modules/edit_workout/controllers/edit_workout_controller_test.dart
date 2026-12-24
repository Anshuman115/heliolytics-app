import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../edit_workout_test_support.dart';

const ApiException _serverError = ApiException(
  type: ApiFailureType.serverError,
  path: '/api/activities/act_01J',
);

const ApiException _rejected = ApiException(
  type: ApiFailureType.clientError,
  path: '/api/activities/act_01J',
  statusCode: 422,
  code: 'invalid_workout_times',
  message: 'End is too soon',
);

void main() {
  setUpAll(registerEditWorkoutFallbacks);
  tearDown(resetGetx);

  late EditWorkoutFixture fixture;

  setUp(() {
    fixture = EditWorkoutFixture()..setUp();
  });

  EditWorkoutController trim([List<HeartRateSample>? samples]) =>
      fixture.controller(
        samples == null ? trimRequest() : trimRequest(samples: samples),
      );

  test('trim opens on the recorded span with the draft and its bars', () {
    final controller = trim();

    expect(controller.mode, EditWorkoutMode.trim);
    expect(controller.pageState, EditWorkoutPageState.trim);
    expect(controller.recordedStart.value, trimRecordedStart);
    expect(controller.recordedEnd.value, trimRecordedEnd);
    expect(controller.start.value, trimDraftStart);
    expect(controller.end.value, trimDraftEnd);
    expect(controller.axisStart.value, trimRecordedStart);
    expect(controller.axisEnd.value, trimRecordedEnd);
    expect(controller.editable, isTrue);
    expect(controller.canUndo, isFalse);
    expect(controller.bars, isNotEmpty);
    expect(controller.bars.length, lessThanOrEqualTo(39));
    for (final bar in controller.bars) {
      expect(bar.slot, inInclusiveRange(0, 38));
      expect(bar.height, inInclusiveRange(42, 69));
      expect(bar.zone, inInclusiveRange(1, 5));
    }
  });

  test(
    'trim without recorded bounds keeps recorded equal to the served span',
    () {
      final request = EditWorkoutRequest.trim(
        id: editWorkoutId,
        dayKey: editWorkoutDayKey,
        start: trimRecordedStart,
        end: trimRecordedEnd,
        samples: trimSamples(),
      );
      final controller = fixture.controller(request);

      expect(controller.recordedStart.value, trimRecordedStart);
      expect(controller.recordedEnd.value, trimRecordedEnd);
      expect(controller.start.value, trimRecordedStart);
      expect(controller.end.value, trimRecordedEnd);
    },
  );

  test(
    'dragging a handle moves the kept range and reads the scrub heart rate',
    () {
      final controller = trim();

      controller.beginDrag(EditWorkoutHandle.start);
      expect(controller.pageState, EditWorkoutPageState.trimDragging);
      expect(controller.dragging.value, EditWorkoutHandle.start);
      controller.setStart(trimDraggedStart);
      controller.setEnd(trimDraggedEnd);

      expect(controller.start.value, trimDraggedStart);
      expect(controller.end.value, trimDraggedEnd);
      expect(controller.activeBpm, 121);
      expect(controller.activeZone, 2);

      controller.endDrag();
      expect(controller.dragging.value, isNull);
      expect(controller.pageState, EditWorkoutPageState.trim);
    },
  );

  test('the scrub zone follows the user profile, not the workout peak', () {
    final fixture = EditWorkoutFixture(
      profile: const HrZoneProfile(maxHr: 160, source: MaxHrSource.manual),
    )..setUp();
    final controller = fixture.controller(trimRequest());

    controller.beginDrag(EditWorkoutHandle.start);
    controller.setStart(trimDraggedStart);

    expect(controller.activeBpm, 121);
    expect(controller.activeZone, 3);
  });

  test('trim handles clamp inside the recorded span and never cross', () {
    final controller = trim();

    controller.setStart(trimRecordedEnd);
    expect(
      controller.start.value,
      trimDraftEnd.subtract(const Duration(minutes: 1)),
    );
    controller.setEnd(trimRecordedStart);
    expect(
      controller.end.value,
      controller.start.value!.add(const Duration(minutes: 1)),
    );
    controller.setStart(trimRecordedStart.subtract(const Duration(hours: 1)));
    expect(controller.start.value, trimRecordedStart);
    controller.setEnd(trimRecordedEnd.add(const Duration(hours: 1)));
    expect(controller.end.value, trimRecordedEnd);
  });

  test(
    'trim save waits in saving, lands the edit and reports the toast',
    () async {
      final controller = trim();
      final pending = Completer<void>();
      fixture.pendingSave = pending;

      final result = controller.save();
      await Future<void>.value();

      expect(controller.saving.value, isTrue);
      expect(controller.pageState, EditWorkoutPageState.saving);
      expect(controller.editable, isFalse);

      pending.complete();
      expect(await result, isTrue);

      expect(controller.saving.value, isFalse);
      expect(controller.saved.value, isTrue);
      expect(controller.pageState, EditWorkoutPageState.saved);
      expect(controller.savedMessage.value, 'Trimmed to 7:12');
      expect(controller.canUndo, isTrue);
      verify(
        () => fixture.activities.updateActivityTimes(
          editWorkoutId,
          start: trimDraftStart,
          end: trimDraftEnd,
        ),
      ).called(1);
      verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
    },
  );

  test(
    'undo after a trim patches the previous times once, then stops',
    () async {
      final controller = trim();
      controller.setStart(trimDraggedStart);
      controller.setEnd(trimDraggedEnd);

      expect(await controller.save(), isTrue);
      expect(controller.savedMessage.value, 'Trimmed to 7:15');
      expect(controller.canUndo, isTrue);

      expect(await controller.undo(), isTrue);

      expect(controller.saved.value, isFalse);
      expect(controller.savedMessage.value, isNull);
      expect(controller.start.value, trimDraftStart);
      expect(controller.end.value, trimDraftEnd);
      expect(controller.pageState, EditWorkoutPageState.trim);
      expect(controller.canUndo, isFalse);
      verify(
        () => fixture.activities.updateActivityTimes(
          editWorkoutId,
          start: trimDraftStart,
          end: trimDraftEnd,
        ),
      ).called(1);
      verify(
        () => fixture.activities.updateActivityTimes(
          editWorkoutId,
          start: trimDraggedStart,
          end: trimDraggedEnd,
        ),
      ).called(1);
      verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(2);

      expect(await controller.undo(), isFalse);
      verifyNoMoreInteractions(fixture.activities);
    },
  );

  test('a failed trim undo keeps the save and may be sent again', () async {
    final controller = trim();
    controller.setStart(trimDraggedStart);
    await controller.save();
    when(
      () => fixture.activities.updateActivityTimes(
        editWorkoutId,
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async => throw _serverError);

    expect(await controller.undo(), isFalse);

    expect(controller.saved.value, isTrue);
    expect(controller.pageState, EditWorkoutPageState.saved);
    expect(controller.undoFailed.value, isTrue);
    expect(controller.canUndo, isTrue);
  });

  test('a 4xx trim save shows the server message without Retry', () async {
    final controller = trim();
    controller.setStart(trimDraggedStart);
    when(
      () => fixture.activities.updateActivityTimes(
        editWorkoutId,
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async => throw _rejected);

    expect(await controller.save(), isFalse);

    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(controller.failureLine, 'End is too soon');
    expect(controller.isRejected, isTrue);
    expect(controller.canRetry, isFalse);
    expect(controller.saving.value, isFalse);
    expect(controller.saved.value, isFalse);
    expect(controller.start.value, trimDraggedStart);

    when(
      () => fixture.activities.updateActivityTimes(
        editWorkoutId,
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async {});
    expect(await controller.retry(), isTrue);
    expect(controller.pageState, EditWorkoutPageState.saved);
  });

  test('a lost trim save keeps the draft and retries the same edit', () async {
    final controller = trim();
    controller.setStart(trimDraggedStart);
    var calls = 0;
    when(
      () => fixture.activities.updateActivityTimes(
        editWorkoutId,
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw _serverError;
    });

    expect(await controller.save(), isFalse);

    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(controller.failureLine, "Cloud didn't answer");
    expect(controller.isRejected, isFalse);
    expect(controller.canRetry, isTrue);
    expect(controller.start.value, trimDraggedStart);

    expect(await controller.retry(), isTrue);
    expect(calls, 2);
    expect(controller.pageState, EditWorkoutPageState.saved);
    expect(controller.savedMessage.value, 'Trimmed to 7:15');
  });

  test('add opens on its draft, 34 minutes and average 142', () {
    final controller = fixture.controller(addRequest());

    expect(controller.mode, EditWorkoutMode.add);
    expect(controller.pageState, EditWorkoutPageState.add);
    expect(controller.dayKey.value, editWorkoutDayKey);
    expect(controller.sportId.value, 'outdoor_cycling');
    expect(controller.sportLabel, 'Outdoor cycling');
    expect(controller.start.value, addDraftStart);
    expect(controller.end.value, addDraftEnd);
    expect(controller.axisStart.value, addAxisStart);
    expect(controller.axisEnd.value, addAxisEnd);
    expect(controller.draftDurationMin, 34);
    expect(controller.draftAvgBpm, 142);
    expect(controller.bars, isNotEmpty);
    for (final bar in controller.bars) {
      expect(bar.height, inInclusiveRange(16, 69));
    }
  });

  test('add without times or sport starts a 34 minute free training draft', () {
    final controller = fixture.controller(
      EditWorkoutRequest.add(dayKey: editWorkoutDayKey, samples: addSamples()),
    );

    expect(controller.sportId.value, 'free_training');
    expect(controller.sportLabel, 'Free training');
    expect(controller.end.value, DateTime.utc(2026, 11, 30, 7, 15));
    expect(controller.start.value, DateTime.utc(2026, 11, 30, 6, 41));
    expect(controller.axisStart.value, addAxisStart);
    expect(controller.axisEnd.value, addAxisEnd);
    expect(controller.draftDurationMin, 34);
  });

  test('add saves the day, sport and times and reports the change', () async {
    final controller = fixture.controller(addRequest());
    final pending = Completer<void>();
    fixture.pendingSave = pending;

    final result = controller.save();
    await Future<void>.value();
    expect(controller.pageState, EditWorkoutPageState.saving);
    pending.complete();

    expect(await result, isTrue);

    expect(controller.pageState, EditWorkoutPageState.saved);
    expect(controller.savedMessage.value, 'Workout added');
    expect(controller.canUndo, isFalse);
    verify(
      () => fixture.activities.createActivity(
        dayKey: editWorkoutDayKey,
        start: addDraftStart,
        end: addDraftEnd,
        sportId: 'outdoor_cycling',
      ),
    ).called(1);
    verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
  });

  test('an add time may be any time of the chosen day, never later', () async {
    final controller = fixture.controller(addRequest());

    controller.setTime(EditWorkoutHandle.start, hour: 7, minute: 0);

    // 07:00 IST, outside the four hours the sheet opened on.
    expect(controller.start.value, DateTime.utc(2026, 11, 30, 1, 30));
    expect(controller.axisStart.value!.isAfter(controller.start.value!), false);

    controller.setTime(EditWorkoutHandle.end, hour: 23, minute: 0);

    expect(controller.end.value, editWorkoutNow);
  });

  test('choosing another day reads that day\'s heart rate', () async {
    final controller = fixture.controller(addRequest());

    controller.chooseDay('2026-11-25');
    await Future<void>.delayed(Duration.zero);

    verify(
      () => fixture.series.fetchHeartRateForDay('2026-11-25'),
    ).called(1);
  });

  test('add sheet picks another day and sport for the POST', () async {
    final controller = fixture.controller(addRequest());

    controller.chooseDay('2026-11-25');
    controller.chooseSport('elliptical');

    expect(controller.dayKey.value, '2026-11-25');
    expect(controller.sportId.value, 'elliptical');
    expect(
      controller.start.value,
      addDraftStart.subtract(const Duration(days: 5)),
    );
    expect(controller.end.value, addDraftEnd.subtract(const Duration(days: 5)));
    expect(await controller.save(), isTrue);
    verify(
      () => fixture.activities.createActivity(
        dayKey: '2026-11-25',
        start: addDraftStart.subtract(const Duration(days: 5)),
        end: addDraftEnd.subtract(const Duration(days: 5)),
        sportId: 'elliptical',
      ),
    ).called(1);
  });

  test('a failed add keeps the draft and retries the POST', () async {
    final controller = fixture.controller(addRequest());
    var calls = 0;
    when(
      () => fixture.activities.createActivity(
        dayKey: any(named: 'dayKey'),
        start: any(named: 'start'),
        end: any(named: 'end'),
        sportId: any(named: 'sportId'),
      ),
    ).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw _serverError;
    });

    expect(await controller.save(), isFalse);
    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(await controller.retry(), isTrue);
    expect(calls, 2);
    expect(controller.pageState, EditWorkoutPageState.saved);
  });

  test(
    'delete waits in saving, lands the delete and leaves no edit toast',
    () async {
      final controller = fixture.controller(deleteRequest());
      final pending = Completer<void>();
      fixture.pendingSave = pending;
      expect(controller.pageState, EditWorkoutPageState.deleteConfirm);
      expect(controller.editable, isFalse);

      final result = controller.deleteWorkout();
      await Future<void>.value();
      expect(controller.pageState, EditWorkoutPageState.saving);
      pending.complete();

      expect(await result, isTrue);

      expect(controller.deleted.value, isTrue);
      expect(controller.savedMessage.value, isNull);
      expect(controller.pageState, EditWorkoutPageState.deleteConfirm);
      expect(controller.canUndo, isFalse);
      verify(() => fixture.activities.deleteActivity(editWorkoutId)).called(1);
      verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
    },
  );

  test('deleting the phone copy discards it without a server delete', () async {
    final controller = fixture.controller(
      EditWorkoutRequest.delete(
        localClientId: 'w_1734',
        dayKey: editWorkoutDayKey,
      ),
    );

    expect(await controller.deleteWorkout(), isTrue);

    expect(controller.deleted.value, isTrue);
    expect(controller.savedMessage.value, isNull);
    expect(controller.canUndo, isFalse);
    expect(await controller.undo(), isFalse);
    verify(() => fixture.recorder.discard('w_1734')).called(1);
    verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
    verifyNever(() => fixture.activities.deleteActivity(any()));
  });

  test('a failed local discard names the discard, not the cloud', () async {
    when(
      () => fixture.recorder.discard('w_1734'),
    ).thenThrow(_serverError);
    final controller = fixture.controller(
      EditWorkoutRequest.delete(
        localClientId: 'w_1734',
        dayKey: editWorkoutDayKey,
      ),
    );

    expect(await controller.deleteWorkout(), isFalse);

    expect(controller.deleted.value, isFalse);
    expect(controller.failureTitle, "Couldn't discard");
    expect(controller.failureLine, "Couldn't discard this copy.");
    verifyNever(() => fixture.activities.deleteActivity(any()));
  });

  test('a failed dismissal offers Retry, not Save again', () async {
    when(
      () => fixture.activities.dismissSuggestion(any()),
    ).thenThrow(_serverError);
    final controller = fixture.controller(suggestedRequest());

    expect(await controller.dismissSuggestion(), isFalse);

    expect(controller.failureTitle, "Couldn't dismiss");
    expect(controller.retryingDismiss, isTrue);
    expect(controller.pageState, EditWorkoutPageState.saveFailed);

    when(
      () => fixture.activities.dismissSuggestion(any()),
    ).thenAnswer((_) async {});
    expect(await controller.retry(), isTrue);
    expect(controller.retryingDismiss, isFalse);
    expect(controller.pageState, EditWorkoutPageState.suggested);
  });

  test('a served delete has no edit-page Undo', () async {
    final controller = fixture.controller(deleteRequest());
    expect(await controller.deleteWorkout(), isTrue);

    expect(controller.canUndo, isFalse);
    expect(await controller.undo(), isFalse);

    verify(() => fixture.activities.deleteActivity(editWorkoutId)).called(1);
    verifyNever(() => fixture.activities.restoreActivity(any()));
  });

  test('a failed delete keeps the confirm and retry deletes again', () async {
    final controller = fixture.controller(deleteRequest());
    var calls = 0;
    when(() => fixture.activities.deleteActivity(editWorkoutId)).thenAnswer((
      _,
    ) async {
      calls++;
      if (calls == 1) throw _rejected;
    });

    expect(await controller.deleteWorkout(), isFalse);

    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(controller.failureLine, 'End is too soon');
    expect(controller.deleted.value, isFalse);
    expect(controller.canRetry, isFalse);

    expect(await controller.retry(), isTrue);
    expect(calls, 2);
    expect(controller.deleted.value, isTrue);
    expect(controller.pageState, EditWorkoutPageState.deleteConfirm);
  });

  test('suggested shows its facts and keeps the suggestion', () async {
    final controller = fixture.controller(suggestedRequest());

    expect(controller.pageState, EditWorkoutPageState.suggested);
    expect(controller.editable, isFalse);
    expect(controller.sportLabel, 'Running');
    expect(controller.suggestionDurationMin, 42);
    expect(controller.suggestionAvgBpm, 148);

    final pending = Completer<void>();
    fixture.pendingSave = pending;
    final result = controller.keepSuggestion();
    await Future<void>.value();
    expect(controller.pageState, EditWorkoutPageState.saving);
    pending.complete();

    expect(await result, isTrue);

    expect(controller.pageState, EditWorkoutPageState.saved);
    expect(controller.savedMessage.value, 'Workout added');
    expect(controller.canUndo, isFalse);
    verify(
      () => fixture.activities.keepActivity(editWorkoutSuggestionId),
    ).called(1);
    verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
  });

  test(
    'suggested dismiss drops the suggestion without a saved toast',
    () async {
      final controller = fixture.controller(suggestedRequest());

      expect(await controller.dismissSuggestion(), isTrue);

      expect(controller.saved.value, isFalse);
      expect(controller.pageState, EditWorkoutPageState.suggested);
      verify(
        () => fixture.activities.dismissSuggestion(editWorkoutSuggestionId),
      ).called(1);
      verify(() => fixture.activities.markChanged(editWorkoutDayKey)).called(1);
    },
  );

  test(
    'a failed suggested keep shows its message and retry keeps it again',
    () async {
      final controller = fixture.controller(suggestedRequest());
      var calls = 0;
      when(
        () => fixture.activities.keepActivity(editWorkoutSuggestionId),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw _rejected;
      });

      expect(await controller.keepSuggestion(), isFalse);
      expect(controller.pageState, EditWorkoutPageState.saveFailed);
      expect(controller.failureLine, 'End is too soon');

      expect(await controller.retry(), isTrue);
      expect(calls, 2);
      expect(controller.pageState, EditWorkoutPageState.saved);
      verifyNever(() => fixture.activities.dismissSuggestion(any()));
    },
  );

  test('a failed dismiss retries the dismiss, not the keep', () async {
    final controller = fixture.controller(suggestedRequest());
    var calls = 0;
    when(
      () => fixture.activities.dismissSuggestion(editWorkoutSuggestionId),
    ).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw _serverError;
    });

    expect(await controller.dismissSuggestion(), isFalse);
    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(await controller.retry(), isTrue);
    expect(calls, 2);
    expect(controller.saved.value, isFalse);
    verifyNever(() => fixture.activities.keepActivity(any()));
  });

  test(
    'a trim without samples reads the day heart rate from the series',
    () async {
      final controller = trim(const []);

      expect(controller.bars, isEmpty);
      await controller.loadSamples();

      expect(controller.samples, isNotEmpty);
      verify(
        () => fixture.series.fetchHeartRateForDay(editWorkoutDayKey),
      ).called(1);
      expect(controller.bars, isNotEmpty);
    },
  );

  test('every OpenPencil Edit workout state is reachable', () async {
    final pending = Completer<void>();
    final states = <EditWorkoutPageState>{};
    EditWorkoutController make(EditWorkoutRequest request) =>
        fixture.controller(request);

    final trimController = make(trimRequest(samples: trimSamples()));
    states.add(trimController.pageState);
    trimController.beginDrag(EditWorkoutHandle.start);
    states.add(trimController.pageState);
    trimController.endDrag();
    make(addRequest());
    states.add(make(addRequest()).pageState);
    states.add(make(suggestedRequest()).pageState);
    states.add(make(deleteRequest()).pageState);

    final savingController = make(addRequest());
    fixture.pendingSave = pending;
    final pendingSave = savingController.save();
    await Future<void>.value();
    states.add(savingController.pageState);
    pending.complete();
    await pendingSave;
    states.add(savingController.pageState);

    fixture.pendingSave = null;
    when(
      () => fixture.activities.createActivity(
        dayKey: any(named: 'dayKey'),
        start: any(named: 'start'),
        end: any(named: 'end'),
        sportId: any(named: 'sportId'),
      ),
    ).thenAnswer((_) async => throw _serverError);
    final failedController = make(addRequest());
    await failedController.save();
    states.add(failedController.pageState);

    expect(states, EditWorkoutPageState.values.toSet());
    expect(states, hasLength(8));
  });
}
