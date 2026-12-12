import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/floors_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<FloorsController> _load(FloorsFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test(
    'a day past its goal draws the loaded page and the ahead chip',
    () async {
      final controller = await _load(FloorsFixture.loaded());

      expect(controller.pageState, FloorsPageState.loaded);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.total, 12);
      expect(controller.goal, 10);
      expect(controller.chip, FloorsChip.ahead);
      expect(controller.goalMet, isTrue);
      expect(controller.asOfClock, '15:10');
      expect(controller.percentOfGoal, 120);
      expect(controller.fillFraction, 1);
      expect(controller.note, isNull);
      expect(controller.dayLabel, 'MON 30 NOV');
    },
  );

  test('the bars mark the peak, the current hour and the zero hours', () async {
    final controller = await _load(FloorsFixture.loaded());

    final bars = controller.bars;
    expect(bars.length, 24);
    expect(bars[7].tone, FloorsBarTone.peak);
    expect(bars[7].height, FloorsController.chartHeight);
    expect(bars[8].tone, FloorsBarTone.past);
    expect(bars[8].height, closeTo(57.33, 0.01));
    expect(bars[6].height, closeTo(28.67, 0.01));
    expect(bars[15].tone, FloorsBarTone.current);
    expect(bars[15].height, FloorsController.zeroBarHeight);
    expect(bars[0].tone, FloorsBarTone.past);
    expect(bars[0].height, FloorsController.zeroBarHeight);
  });

  test(
    'the strip classes the last 30 days and rings the selected day',
    () async {
      final controller = await _load(FloorsFixture.loaded());

      final dots = controller.dots;
      expect(dots.length, FloorsController.stripDays);
      expect(dots.first.band, FloorsDayBand.close);
      expect(dots[1].band, FloorsDayBand.met);
      expect(dots[11].band, FloorsDayBand.low);
      expect(dots.last.isToday, isTrue);
      expect(dots.last.band, FloorsDayBand.met);
      expect(dots.last.dayKey, healthDayKey);
    },
  );

  test('a recorded day with no floors is a flat day', () async {
    final controller = await _load(FloorsFixture.flatDay());

    expect(controller.pageState, FloorsPageState.flatDay);
    expect(controller.total, 0);
    expect(controller.chip, FloorsChip.none);
    expect(controller.goalMet, isFalse);
    expect(controller.percentOfGoal, 0);
    expect(controller.fillFraction, 0);
    expect(controller.note, 'flat day');
    expect(controller.dots.last.band, FloorsDayBand.low);
  });

  test('a day with no recorded minute is never counted', () async {
    final controller = await _load(FloorsFixture.neverCounted());

    expect(controller.pageState, FloorsPageState.neverCounted);
    expect(controller.total, isNull);
    expect(controller.asOfClock, isNull);
    expect(controller.chip, FloorsChip.none);
    expect(controller.percentOfGoal, isNull);
    expect(
      controller.bars.every((bar) => bar.tone == FloorsBarTone.past),
      isTrue,
    );
    expect(
      controller.dots.every((dot) => dot.band == FloorsDayBand.none),
      isTrue,
    );
    expect(controller.dots.every((dot) => !dot.isToday), isTrue);
    expect(controller.note, isNull);
  });

  test('a failed request draws the notice and its note', () async {
    final controller = await _load(FloorsFixture.failed());

    expect(controller.pageState, FloorsPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.note, 'cloud is quiet');
  });

  test('a server without the route draws the notice', () async {
    final fixture = FloorsFixture.loaded();
    final controller = await _load(fixture);
    when(() => fixture.health.fetchFloors(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/floors',
      ),
    );

    await controller.load();

    expect(controller.pageState, FloorsPageState.failed);
    expect(controller.status.value, LoadStatus.notConfigured);
  });

  test('a pending request keeps the loading state', () async {
    final controller = FloorsFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, FloorsPageState.loading);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(FloorsFixture.notesFail());

    expect(controller.pageState, FloorsPageState.loaded);
    expect(controller.note, isNull);
  });

  test('a positive total under the goal is loaded without the chip', () async {
    final controller = await _load(FloorsFixture.loaded());

    controller.floors.value = FloorsDay(
      dayKey: healthDayKey,
      total: 4,
      goal: 10,
      asOfAt: healthIst(12, 0),
    );

    expect(controller.pageState, FloorsPageState.loaded);
    expect(controller.chip, FloorsChip.none);
    expect(controller.percentOfGoal, 40);
    expect(controller.fillFraction, 0.4);

    controller.floors.value = FloorsDay(
      dayKey: healthDayKey,
      total: 10,
      goal: 10,
      goalMetAt: healthIst(12, 0),
      asOfAt: healthIst(13, 0),
    );

    expect(controller.chip, FloorsChip.ahead);
    expect(controller.percentOfGoal, 100);
    expect(controller.fillFraction, 1);
  });

  test('the strip pads a short 30 day list on the left', () async {
    final controller = await _load(FloorsFixture.loaded());

    controller.floors.value = FloorsDay(
      dayKey: healthDayKey,
      total: 12,
      goal: 10,
      goalMetAt: healthIst(9, 42),
      asOfAt: healthIst(15, 10),
      totals30: const [
        FloorsDayTotal(
          dayKey: '2026-11-29',
          floors: 9,
          classification: 'close',
        ),
        FloorsDayTotal(dayKey: healthDayKey, floors: 12, classification: 'met'),
      ],
    );

    final dots = controller.dots;
    expect(dots.length, FloorsController.stripDays);
    expect(dots[27].band, FloorsDayBand.none);
    expect(dots[27].dayKey, isNull);
    expect(dots[28].band, FloorsDayBand.close);
    expect(dots.last.band, FloorsDayBand.met);
    expect(dots.last.isToday, isTrue);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(FloorsFixture.loaded());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.dayLabel, 'SUN 29 NOV');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = FloorsFixture.loaded();
    final old = Completer<FloorsDay>();
    final fresh = Completer<FloorsDay>();
    when(
      () => fixture.health.fetchFloors('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchFloors('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: FloorsController.noteSlot),
    );
    final controller = FloorsController(
      dayKey: '2026-11-30',
      health: fixture.health,
      notes: fixture.notes,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const FloorsDay(dayKey: '2026-11-29', total: 3, goal: 10));
    await newLoad;
    old.complete(const FloorsDay(dayKey: '2026-11-30', total: 12, goal: 12));
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.floors.value?.total, 3);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = FloorsFixture.loaded();
    final old = Completer<FloorsDay>();
    final fresh = Completer<FloorsDay>();
    when(
      () => fixture.health.fetchFloors('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchFloors('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: FloorsController.noteSlot),
    );
    final controller = FloorsController(
      dayKey: '2026-11-30',
      health: fixture.health,
      notes: fixture.notes,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const FloorsDay(dayKey: '2026-11-29', total: 3, goal: 10));
    await newLoad;
    old.completeError(
      const ApiException(type: ApiFailureType.serverError, path: '/api/floors'),
    );
    await staleLoad;

    expect(controller.floors.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });
}
