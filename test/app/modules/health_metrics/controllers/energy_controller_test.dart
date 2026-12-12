import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<EnergyController> _load(EnergyFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('a full day draws the curve, the chips and the note', () async {
    final fixture = EnergyFixture.dayCurve();
    final controller = await _load(fixture);

    expect(controller.pageState, EnergyPageState.dayCurve);
    expect(controller.status.value.name, 'ready');
    expect(controller.now, 62);
    expect(controller.recharged, 54);
    expect(controller.drained, 26);
    expect(controller.waking, 88);
    expect(controller.chip, EnergyChip.good);
    expect(controller.note, 'a good charge');
    expect(controller.curveEndsAtClock, '18:20');
    expect(controller.dayLabel, 'MON 30 NOV');
    expect(controller.series, isNotEmpty);
    expect(controller.hasCurve, isTrue);
    expect(controller.asleepBand, (from: 0, to: 405));
  });

  test('a battery at or under 25 turns the chip running low', () async {
    final day = EnergyFixture.dayCurve();
    final controller = await _load(day);

    controller.energy.value = const EnergyDay(dayKey: healthDayKey, now: 25);
    expect(controller.pageState, EnergyPageState.low);
    expect(controller.chip, EnergyChip.runningLow);

    controller.energy.value = const EnergyDay(dayKey: healthDayKey, now: 26);
    expect(controller.pageState, EnergyPageState.dayCurve);
    expect(controller.chip, EnergyChip.good);
  });

  test('the low day keeps its numbers and its own note', () async {
    final controller = await _load(EnergyFixture.low());

    expect(controller.pageState, EnergyPageState.low);
    expect(controller.now, 18);
    expect(controller.chip, EnergyChip.runningLow);
    expect(controller.note, 'rest early tonight');
  });

  test('the breakdown sheet is a state over the day curve', () async {
    final controller = await _load(EnergyFixture.breakdown());

    expect(controller.pageState, EnergyPageState.breakdown);
    expect(controller.showsBody, isTrue);
    expect(controller.note, isNull);
    expect(controller.drainFractions.length, 3);
    expect(
      controller.drainFractions.reduce((a, b) => a + b),
      closeTo(1, 0.001),
    );
    expect(controller.drainDominant, EnergyDrainPart.movement);

    controller.closeBreakdown();
    expect(controller.pageState, EnergyPageState.dayCurve);
  });

  test('the first night draws dashes and no chip', () async {
    final controller = await _load(EnergyFixture.firstNight());

    expect(controller.pageState, EnergyPageState.firstNight);
    expect(controller.now, isNull);
    expect(controller.chip, isNull);
    expect(controller.hasCurve, isFalse);
    expect(controller.note, isNull);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(EnergyFixture.failed());

    expect(controller.pageState, EnergyPageState.failed);
    expect(controller.status.value.name, 'failed');
  });

  test('a pending request keeps the loading state', () async {
    final controller = EnergyFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, EnergyPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(EnergyFixture.offline());

    expect(controller.pageState, EnergyPageState.offline);
    expect(controller.savedCopyClock, '09:40');
    expect(controller.note, isNull);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(EnergyFixture.notesFail());

    expect(controller.pageState, EnergyPageState.dayCurve);
    expect(controller.note, isNull);
  });

  test('a failed sleep read leaves the asleep band empty', () async {
    final controller = await _load(EnergyFixture.sleepFails());

    expect(controller.pageState, EnergyPageState.dayCurve);
    expect(controller.asleepBand, isNull);
  });

  test('moving the day reads it again', () async {
    final fixture = EnergyFixture.dayCurve();
    final controller = await _load(fixture);

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.dayLabel, 'SUN 29 NOV');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = EnergyFixture.dayCurve();
    final old = Completer<EnergyDay>();
    final fresh = Completer<EnergyDay>();
    when(
      () => fixture.energy.fetchDay('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.energy.fetchDay('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(
      () => fixture.notes.fetchDay(any()),
    ).thenAnswer((_) async => healthNotes(null));
    when(
      () => fixture.sleepService.fetchDay(any()),
    ).thenAnswer((_) async => null);
    final controller = EnergyController(
      dayKey: '2026-11-30',
      energy: fixture.energy,
      sleep: fixture.sleepService,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const EnergyDay(dayKey: '2026-11-29', now: 50));
    await newLoad;
    old.complete(const EnergyDay(dayKey: '2026-11-30', now: 70));
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.energy.value?.dayKey, '2026-11-29');
    expect(controller.now, 50);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = EnergyFixture.dayCurve();
    final old = Completer<EnergyDay>();
    final fresh = Completer<EnergyDay>();
    when(
      () => fixture.energy.fetchDay('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.energy.fetchDay('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(
      () => fixture.notes.fetchDay(any()),
    ).thenAnswer((_) async => healthNotes(null));
    when(
      () => fixture.sleepService.fetchDay(any()),
    ).thenAnswer((_) async => null);
    final controller = EnergyController(
      dayKey: '2026-11-30',
      energy: fixture.energy,
      sleep: fixture.sleepService,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const EnergyDay(dayKey: '2026-11-29', now: 50));
    await newLoad;
    old.completeError(
      const ApiException(type: ApiFailureType.serverError, path: '/api/energy'),
    );
    await staleLoad;

    expect(controller.energy.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a tied or empty drain split names no dominant part', () async {
    final controller = await _load(EnergyFixture.dayCurve());

    controller.energy.value = const EnergyDay(
      dayKey: healthDayKey,
      drainSplit: EnergyDrainSplit(movement: 5, stress: 5, awake: 1),
    );
    expect(controller.drainDominant, isNull);

    controller.energy.value = const EnergyDay(
      dayKey: healthDayKey,
      drainSplit: EnergyDrainSplit(movement: 0, stress: 0, awake: 0),
    );
    expect(controller.drainDominant, isNull);
  });
}
