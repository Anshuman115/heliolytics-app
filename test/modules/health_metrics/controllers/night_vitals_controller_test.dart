import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/night_vitals.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/health_metrics/controllers/night_vitals_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<NightVitalsController> _load(NightVitalsFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test(
    'a night with heart rate draws the lines and the three figures',
    () async {
      final controller = await _load(NightVitalsFixture.lines());

      expect(controller.pageState, NightVitalsPageState.lines);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.hrMin, 47);
      expect(controller.hrAvgAsleep, 54);
      expect(controller.hrv, 52);
      expect(controller.hasNightHr, isTrue);
      expect(controller.hrSeries, hasLength(3));
      expect(controller.breathSeries, hasLength(3));
      expect(controller.breathMean, closeTo(14.2, 0.001));
      expect(controller.hrMinClock, '03:40');
      expect(controller.sleepStartClock, '22:58');
      expect(controller.sleepEndClock, '06:44');
      expect(controller.note, 'settled early');
      expect(controller.savedCopyClock, isNull);
    },
  );

  test('an empty heart rate line draws the no-night-hr state', () async {
    final controller = await _load(NightVitalsFixture.noNightHr());

    expect(controller.pageState, NightVitalsPageState.noNightHr);
    expect(controller.hasNightHr, isFalse);
    expect(controller.hrMin, isNull);
    expect(controller.hrAvgAsleep, isNull);
    expect(controller.breathMean, isNull);
    expect(controller.sleepStartClock, '22:58');
    expect(controller.note, 'strap was off');
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(NightVitalsFixture.failed());

    expect(controller.pageState, NightVitalsPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = NightVitalsFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, NightVitalsPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(NightVitalsFixture.offline());

    expect(controller.pageState, NightVitalsPageState.offline);
    expect(controller.savedCopyClock, '09:02');
    expect(controller.hrMin, 47);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(NightVitalsFixture.notesFail());

    expect(controller.pageState, NightVitalsPageState.lines);
    expect(controller.note, isNull);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(NightVitalsFixture.lines());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
  });

  test('next day with a failed note read keeps no old note', () async {
    final fixture = NightVitalsFixture.lines();
    when(
      () => fixture.sleep.fetchNightVitals(any()),
    ).thenAnswer((_) async => fixture.night!);
    when(() => fixture.notes.fetchDay('2026-11-30')).thenAnswer(
      (_) async =>
          healthNotes('settled early', slot: NightVitalsController.noteSlot),
    );
    when(() => fixture.notes.fetchDay('2026-11-29')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/notes',
      ),
    );
    final controller = NightVitalsController(
      dayKey: healthDayKey,
      sleep: fixture.sleep,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    await controller.load();
    expect(controller.note, 'settled early');

    await controller.setDay('2026-11-29');

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.hrMin, 47);
    expect(controller.note, isNull);
  });

  test('a late note for an old day never replaces the new day note', () async {
    final fixture = NightVitalsFixture.lines();
    final oldNotes = Completer<DayNotes>();
    when(
      () => fixture.notes.fetchDay('2026-11-30'),
    ).thenAnswer((_) => oldNotes.future);
    when(() => fixture.notes.fetchDay('2026-11-29')).thenAnswer(
      (_) async =>
          healthNotes('fresh note', slot: NightVitalsController.noteSlot),
    );
    when(
      () => fixture.sleep.fetchNightVitals(any()),
    ).thenAnswer((_) async => fixture.night!);
    final controller = NightVitalsController(
      dayKey: healthDayKey,
      sleep: fixture.sleep,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    await controller.setDay('2026-11-29');
    oldNotes.complete(
      healthNotes('old note', slot: NightVitalsController.noteSlot),
    );
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.note, 'fresh note');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = NightVitalsFixture.lines();
    final old = Completer<NightVitals>();
    final fresh = Completer<NightVitals>();
    when(
      () => fixture.sleep.fetchNightVitals('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.sleep.fetchNightVitals('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: NightVitalsController.noteSlot),
    );
    final controller = NightVitalsController(
      dayKey: healthDayKey,
      sleep: fixture.sleep,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const NightVitals(dayKey: '2026-11-29', hrMin: 49, hrAvgAsleep: 55),
    );
    await newLoad;
    old.complete(fixture.night!);
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.night.value?.dayKey, '2026-11-29');
    expect(controller.hrMin, 49);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = NightVitalsFixture.lines();
    final old = Completer<NightVitals>();
    final fresh = Completer<NightVitals>();
    when(
      () => fixture.sleep.fetchNightVitals('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.sleep.fetchNightVitals('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: NightVitalsController.noteSlot),
    );
    final controller = NightVitalsController(
      dayKey: healthDayKey,
      sleep: fixture.sleep,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const NightVitals(dayKey: '2026-11-29', hrMin: 49, hrAvgAsleep: 55),
    );
    await newLoad;
    old.completeError(
      const ApiException(type: ApiFailureType.serverError, path: '/api/nights'),
    );
    await staleLoad;

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.hrMin, 49);
  });

  group('the shared time axis', () {
    final evening = DateTime.utc(2026, 11, 29, 17);

    NightVitalsPoint at(int minutes, double value) => NightVitalsPoint(
      ts: evening.add(Duration(minutes: minutes)),
      value: value,
    );

    test('is the sleep window, however late a line starts', () async {
      final controller = await _load(
        NightVitalsFixture.of(
          NightVitals(
            dayKey: healthDayKey,
            sleepStart: evening,
            sleepEnd: evening.add(const Duration(hours: 8)),
            hrSeries: [at(90, 58), at(95, 57)],
            breathSeries: [at(5, 14), at(10, 14.2)],
          ),
        ),
      );

      expect(controller.axis, (evening, evening.add(const Duration(hours: 8))));
      expect(controller.clockTimes, hasLength(4));
      expect(
        controller.clockTimes[1],
        evening.add(const Duration(hours: 2, minutes: 40)),
      );
    });

    test('spans both lines when the window is missing or empty', () async {
      for (final end in [null, evening]) {
        final controller = await _load(
          NightVitalsFixture.of(
            NightVitals(
              dayKey: healthDayKey,
              sleepStart: evening,
              sleepEnd: end,
              hrSeries: [at(90, 58), at(95, 57)],
              breathSeries: [at(5, 14), at(10, 14.2)],
            ),
          ),
        );
        expect(controller.axis, (at(5, 0).ts, at(95, 0).ts));
        resetGetx();
      }
    });

    test('is one instant for one reading, and nothing for none', () async {
      final single = await _load(
        NightVitalsFixture.of(
          NightVitals(dayKey: healthDayKey, breathSeries: [at(5, 14)]),
        ),
      );
      expect(single.axis, (at(5, 0).ts, at(5, 0).ts));
      expect(single.clockTimes, [at(5, 0).ts]);
      resetGetx();

      final none = await _load(
        NightVitalsFixture.of(const NightVitals(dayKey: healthDayKey)),
      );
      expect(none.axis, isNull);
      expect(none.clockTimes, isEmpty);
    });

    test('the low sits on the point whose five minutes hold it', () async {
      Future<NightVitalsPoint?> lowAt(int minutes) async {
        final controller = await _load(
          NightVitalsFixture.of(
            NightVitals(
              dayKey: healthDayKey,
              hrMin: 47,
              hrMinAt: evening.add(Duration(minutes: minutes)),
              hrSeries: [at(10, 52), at(15, 50), at(40, 55)],
            ),
          ),
        );
        final low = controller.hrLowPoint;
        resetGetx();
        return low;
      }

      expect((await lowAt(19))?.value, 50);
      expect(await lowAt(20), isNull);
      expect(await lowAt(9), isNull);
    });

    test('breathing and HRV survive a night without heart rate', () async {
      final controller = await _load(
        NightVitalsFixture.of(
          NightVitals(
            dayKey: healthDayKey,
            hrv: 52,
            breathSeries: [at(5, 14), at(10, 15)],
          ),
        ),
      );

      expect(controller.pageState, NightVitalsPageState.noNightHr);
      expect(controller.breathMean, 14.5);
      expect(controller.hrv, 52);
      expect(controller.axis, isNotNull);
    });
  });
}
