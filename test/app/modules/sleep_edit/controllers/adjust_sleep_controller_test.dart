import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';

import '../sleep_edit_test_support.dart';

void main() {
  setUpAll(registerSleepEditFallbacks);

  late MockSleepService sleep;
  late MockNotesService notes;
  late MockMetricSeriesService series;

  setUp(() {
    sleep = MockSleepService();
    notes = MockNotesService();
    series = MockMetricSeriesService();
    when(
      () => notes.fetchDay(sleepEditDayKey),
    ).thenAnswer((_) async => sleepEditNotes('heart rate barely dropped'));
    when(
      () => series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => const <HeartRateSample>[]);
  });

  AdjustSleepController controller({String? id = sleepEditId}) =>
      AdjustSleepController(
        sleepId: id,
        sleep: sleep,
        notes: notes,
        series: series,
      );

  Future<AdjustSleepController> loaded({SleepTimes? session}) async {
    when(
      () => sleep.fetchTimes(sleepEditId),
    ).thenAnswer((_) async => session ?? nightTimes());
    final result = controller();
    await result.load();
    return result;
  }

  test('starts in loading and reads the session into the trim bar', () async {
    when(
      () => sleep.fetchTimes(sleepEditId),
    ).thenAnswer((_) async => nightTimes());
    final adjust = controller();
    expect(adjust.pageState, AdjustSleepPageState.loading);

    await adjust.load();

    expect(adjust.pageState, AdjustSleepPageState.trimBar);
    expect(adjust.startClockMin, 22 * 60 + 58);
    expect(adjust.endClockMin, 6 * 60 + 44);
    expect(adjust.durationMin, 466);
    expect(
      adjust.axisStartMin,
      22 * 60 + 58 - AdjustSleepController.axisPadMin,
    );
    expect(
      adjust.axisEndMin,
      6 * 60 + 44 + 24 * 60 + AdjustSleepController.axisPadMin,
    );
    expect(adjust.usingStrapTimes, isTrue);
    expect(adjust.canSave, isFalse);
    expect(adjust.nap, isFalse);
    expect(adjust.note, 'heart rate barely dropped');
    verify(() => notes.fetchDay(sleepEditDayKey)).called(1);
  });

  test('a nap is the nap trim state', () async {
    final adjust = await loaded(session: napTimes);

    expect(adjust.pageState, AdjustSleepPageState.napTrim);
    expect(adjust.nap, isTrue);
    expect(adjust.durationMin, 42);
    expect(adjust.startClockMin, 14 * 60 + 10);
    expect(adjust.endClockMin, 14 * 60 + 52);
  });

  test('moving a handle makes the session trimmed', () async {
    final adjust = await loaded();

    adjust.setStart(23 * 60 + 10);

    expect(adjust.pageState, AdjustSleepPageState.trimming);
    expect(adjust.edited, isTrue);
    expect(adjust.usingStrapTimes, isFalse);
    expect(adjust.canSave, isTrue);
    expect(adjust.startClockMin, 23 * 60 + 10);
    expect(adjust.durationMin, 454);
  });

  test('a wake handle before the bed handle is invalid times', () async {
    final adjust = await loaded();

    adjust.setStart(4 * 60 + 15 + 24 * 60);
    adjust.setEnd(1 * 60 + 40 + 24 * 60);

    expect(adjust.pageState, AdjustSleepPageState.invalidTimes);
    expect(adjust.invalid, isTrue);
    expect(adjust.startClockMin, 4 * 60 + 15);
    expect(adjust.endClockMin, 1 * 60 + 40);
    expect(adjust.durationMin, isNull);
    expect(adjust.canSave, isFalse);
  });

  test('the handles stop at the strap bounds, not the padded axis', () async {
    final adjust = await loaded();

    adjust.setStart(0);
    adjust.setEnd(100000);

    expect(adjust.startMin, adjust.strapStartMin);
    expect(adjust.endMin, adjust.strapEndMin);
    expect(adjust.invalid, isFalse);
    expect(adjust.edited, isFalse);
    expect(adjust.canSave, isFalse);
  });

  test('a draft outside the original bounds cannot save', () async {
    final outside = SleepTimes(
      id: sleepEditId,
      dayKey: sleepEditDayKey,
      start: DateTime.utc(2026, 11, 30, 17, 0),
      end: DateTime.utc(2026, 12, 1, 1, 14),
      originalStart: DateTime.utc(2026, 11, 30, 17, 28),
      originalEnd: DateTime.utc(2026, 12, 1, 1, 14),
      score: 86,
      efficiencyPct: 95,
      stageMin: const SleepStageMinutes(
        deep: 98,
        rem: 112,
        light: 231,
        wake: 25,
      ),
    );
    final adjust = await loaded(session: outside);

    expect(adjust.edited, isTrue);
    expect(adjust.invalid, isFalse);
    expect(adjust.canSave, isFalse);
    expect(await adjust.save(), isFalse);
    verifyNever(() => sleep.saveTimes(any(), any()));
  });

  test('a 422 invalid_range shows the server message', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/sleep/slp_01J',
        statusCode: 422,
        code: 'invalid_range',
        message: 'from must not be after to',
      ),
    );

    expect(await adjust.save(), isFalse);

    expect(adjust.pageState, AdjustSleepPageState.saveFailed);
    expect(adjust.saveError.value?.code, 'invalid_range');
    expect(adjust.saveError.value?.message, 'from must not be after to');
  });

  test('the strap times put both handles back', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);

    adjust.useStrapTimes();

    expect(adjust.pageState, AdjustSleepPageState.trimBar);
    expect(adjust.edited, isFalse);
    expect(adjust.startClockMin, 22 * 60 + 58);
    expect(adjust.endClockMin, 6 * 60 + 44);
  });

  test(
    'the strap times on a trimmed night can be saved to clear the edit',
    () async {
      final adjust = await loaded(session: trimmedNight);
      expect(adjust.pageState, AdjustSleepPageState.trimming);
      expect(adjust.canSave, isFalse);

      adjust.useStrapTimes();

      expect(adjust.edited, isFalse);
      expect(adjust.canSave, isTrue);
      final sent = <SleepTimesUpdate>[];
      when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer((
        invocation,
      ) async {
        sent.add(invocation.positionalArguments[1] as SleepTimesUpdate);
        return nightTimes();
      });

      expect(await adjust.save(), isTrue);

      expect(sent.single.toJson(), {
        'start': '2026-11-30T17:28:00.000Z',
        'end': '2026-12-01T01:14:00.000Z',
      });
      expect(adjust.score, 86);
      expect(adjust.canSave, isFalse);
    },
  );

  test('an unedited night cannot save at its served times', () async {
    final adjust = await loaded();
    expect(adjust.canSave, isFalse);

    adjust.setStart(23 * 60 + 10);
    expect(adjust.canSave, isTrue);
    adjust.useStrapTimes();
    expect(adjust.canSave, isFalse);
  });

  test('a save sends the trimmed instants and reports the score', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    final sent = <SleepTimesUpdate>[];
    when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer((
      invocation,
    ) async {
      sent.add(invocation.positionalArguments[1] as SleepTimesUpdate);
      return trimmedNight;
    });

    expect(await adjust.save(), isTrue);

    expect(sent.single.toJson(), {
      'start': '2026-11-30T17:40:00.000Z',
      'end': '2026-12-01T01:14:00.000Z',
    });
    expect(adjust.pageState, AdjustSleepPageState.saved);
    expect(adjust.saved.value, isTrue);
    expect(adjust.savedScore.value, 85);
    expect(adjust.score, 85);
    expect(adjust.canSave, isFalse);
    adjust.setStart(23 * 60 + 15);
    expect(adjust.canSave, isTrue);
  });

  test('the handles stay put while a save is in flight', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    final pendingSave = Completer<SleepTimes>();
    when(
      () => sleep.saveTimes(sleepEditId, any()),
    ).thenAnswer((_) => pendingSave.future);
    final saving = adjust.save();

    adjust.setStart(23 * 60 + 40);
    adjust.setEnd(5 * 60 + 30 + 24 * 60);

    expect(adjust.startClockMin, 23 * 60 + 10);
    expect(adjust.endClockMin, 6 * 60 + 44);
    pendingSave.complete(trimmedNight);
    await saving;
    adjust.setStart(23 * 60 + 40);
    expect(adjust.startClockMin, 23 * 60 + 40);
  });

  test('a save failure keeps the edits', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/sleep/slp_01J',
        statusCode: 422,
        code: 'invalid_sleep_times',
        message: 'Wake is before bed',
      ),
    );

    expect(await adjust.save(), isFalse);

    expect(adjust.pageState, AdjustSleepPageState.saveFailed);
    expect(adjust.saveFailed.value, isTrue);
    expect(adjust.saveError.value?.message, 'Wake is before bed');
    expect(adjust.saved.value, isFalse);
    expect(adjust.startClockMin, 23 * 60 + 10);
    expect(adjust.endClockMin, 6 * 60 + 44);
    expect(adjust.edited, isTrue);
  });

  test('a save failure without a message leaves saveError empty', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep/slp_01J',
      ),
    );

    expect(await adjust.save(), isFalse);

    expect(adjust.pageState, AdjustSleepPageState.saveFailed);
    expect(adjust.saveError.value?.message, isNull);
  });

  test('retry saves again after a failure', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    var calls = 0;
    when(() => sleep.saveTimes(sleepEditId, any())).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep/slp_01J',
        );
      }
      return trimmedNight;
    });
    await adjust.save();

    expect(await adjust.retry(), isTrue);

    expect(adjust.pageState, AdjustSleepPageState.saved);
    expect(adjust.savedScore.value, 85);
    verify(() => sleep.saveTimes(sleepEditId, any())).called(2);
  });

  test('an unchanged or invalid pair is never sent', () async {
    final adjust = await loaded();

    expect(await adjust.save(), isFalse);
    adjust.setStart(4 * 60 + 15 + 24 * 60);
    adjust.setEnd(1 * 60 + 40 + 24 * 60);
    expect(await adjust.save(), isFalse);

    verifyNever(() => sleep.saveTimes(any(), any()));
  });

  test('a save answer that arrives after a newer read is dropped', () async {
    final adjust = await loaded();
    adjust.setStart(23 * 60 + 10);
    final pendingSave = Completer<SleepTimes>();
    when(
      () => sleep.saveTimes(sleepEditId, any()),
    ).thenAnswer((_) => pendingSave.future);
    final saving = adjust.save();

    when(
      () => sleep.fetchTimes(sleepEditId),
    ).thenAnswer((_) async => nightTimes());
    await adjust.load();
    pendingSave.complete(trimmedNight);

    expect(await saving, isFalse);
    expect(adjust.saved.value, isFalse);
    expect(adjust.pageState, AdjustSleepPageState.trimBar);
    expect(adjust.startClockMin, 22 * 60 + 58);
  });

  test('a notes failure leaves the note out', () async {
    when(() => notes.fetchDay(sleepEditDayKey)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/notes',
      ),
    );

    final adjust = await loaded(session: napTimes);

    expect(adjust.pageState, AdjustSleepPageState.napTrim);
    expect(adjust.note, isNull);
  });

  test('a failed read is the error state', () async {
    when(() => sleep.fetchTimes(sleepEditId)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep/slp_01J',
      ),
    );
    final adjust = controller();

    await adjust.load();

    expect(adjust.pageState, AdjustSleepPageState.error);
    expect(adjust.status.value, LoadStatus.failed);
  });

  test('a route without an id is the error state', () async {
    final adjust = controller(id: null);

    await adjust.load();

    expect(adjust.pageState, AdjustSleepPageState.error);
    verifyNever(() => sleep.fetchTimes(any()));
  });

  test('a pending read stays loading until it lands', () async {
    final pending = Completer<SleepTimes>();
    when(() => sleep.fetchTimes(sleepEditId)).thenAnswer((_) => pending.future);
    final adjust = controller();

    final loading = adjust.load();
    expect(adjust.pageState, AdjustSleepPageState.loading);

    pending.complete(napTimes);
    await loading;

    expect(adjust.pageState, AdjustSleepPageState.napTrim);
  });

  test('a session without times is the error state', () async {
    final adjust = await loaded(
      session: const SleepTimes(id: sleepEditId, dayKey: sleepEditDayKey),
    );

    expect(adjust.pageState, AdjustSleepPageState.error);
  });

  test('the heart rate line keeps only the axis span', () {
    final from = DateTime.utc(2026, 11, 30, 15, 28);
    final to = DateTime.utc(2026, 12, 1, 3, 14);

    final kept = AdjustSleepController.heartRateOnAxis(
      [
        [_hr(from.subtract(const Duration(minutes: 30)), 54), _hr(from, 58)],
        [_hr(to, 52), _hr(to.add(const Duration(minutes: 1)), 50)],
      ],
      from: from,
      to: to,
    );

    expect(kept.map((sample) => sample.bpm), [58, 52]);
  });

  test('the heart rate line joins every day the axis spans', () async {
    when(() => series.fetchHeartRateForDay('2026-11-30')).thenAnswer(
      (_) async => [
        _hr(DateTime.utc(2026, 11, 30, 15, 28), 58),
        _hr(DateTime.utc(2026, 11, 30, 16, 0), 60),
      ],
    );
    when(() => series.fetchHeartRateForDay('2026-12-01')).thenAnswer(
      (_) async => [
        _hr(DateTime.utc(2026, 12, 1, 3, 14), 52),
        _hr(DateTime.utc(2026, 12, 1, 5, 0), 51),
      ],
    );

    final adjust = await loaded();

    expect(adjust.heartRate.map((sample) => sample.bpm), [58, 60, 52]);
    expect(
      adjust.minuteOnAxis(adjust.heartRate.first.sampledAt),
      adjust.axisStartMin,
    );
    verify(() => series.fetchHeartRateForDay('2026-11-30')).called(1);
    verify(() => series.fetchHeartRateForDay('2026-12-01')).called(1);
  });

  test('a nap reads one day of heart rate', () async {
    final adjust = await loaded(session: napTimes);

    expect(adjust.pageState, AdjustSleepPageState.napTrim);
    verify(() => series.fetchHeartRateForDay('2026-11-30')).called(1);
    verifyNever(() => series.fetchHeartRateForDay('2026-12-01'));
  });

  test('a heart rate failure leaves the line empty', () async {
    when(() => series.fetchHeartRateForDay('2026-11-30')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/metrics/hr',
      ),
    );

    final adjust = await loaded();

    expect(adjust.pageState, AdjustSleepPageState.trimBar);
    expect(adjust.heartRate, isEmpty);
    expect(adjust.note, 'heart rate barely dropped');
  });
}

HeartRateSample _hr(DateTime at, int bpm) => HeartRateSample(
  dayKey: dayKeyFor(istWallClock(at)),
  sampledAt: at,
  bpm: bpm,
);
