import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/breathing_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<BreathingController> _load(BreathingFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

/// Replaces last night with [perHour] against a [low] to [high] band.
void _setLastNight(
  BreathingController controller, {
  double? perHour,
  double? low = 2.5,
  double? high = 5.5,
}) {
  controller.breathing.value = BreathingDay(
    dayKey: healthDayKey,
    perHour: perHour,
    band: BreathingBand(low: low, high: high),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('the in-band state draws the count, the rate and the note', () async {
    final controller = await _load(BreathingFixture.inBand());

    expect(controller.pageState, BreathingPageState.inBand);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.events, 33);
    expect(controller.perHour, 4.2);
    expect(controller.bandLow, 2.5);
    expect(controller.bandHigh, 5.5);
    expect(controller.zone, NormalZone.normal);
    expect(controller.note, 'a quiet night');
    expect(controller.savedCopyClock, isNull);
    expect(controller.infoOpen.value, isFalse);
  });

  test('the zones come from the band edges', () async {
    final controller = await _load(BreathingFixture.inBand());

    _setLastNight(controller, perHour: 2.5);
    expect(controller.zone, NormalZone.normal);
    expect(controller.pageState, BreathingPageState.inBand);

    _setLastNight(controller, perHour: 5.5);
    expect(controller.zone, NormalZone.normal);
    expect(controller.pageState, BreathingPageState.inBand);

    _setLastNight(controller, perHour: 2.4);
    expect(controller.zone, NormalZone.low);
    expect(controller.pageState, BreathingPageState.inBand);

    _setLastNight(controller, perHour: 5.6);
    expect(controller.zone, NormalZone.high);
    expect(controller.pageState, BreathingPageState.aboveBand);

    _setLastNight(controller, perHour: null);
    expect(controller.zone, isNull);
    expect(controller.pageState, BreathingPageState.noData);

    _setLastNight(controller, perHour: 4.2, low: null, high: null);
    expect(controller.zone, isNull);
    expect(controller.pageState, BreathingPageState.inBand);
  });

  test('an above-band night draws the above-band state', () async {
    final controller = await _load(BreathingFixture.aboveBand());

    expect(controller.pageState, BreathingPageState.aboveBand);
    expect(controller.events, 47);
    expect(controller.perHour, 7.8);
    expect(controller.zone, NormalZone.high);
    expect(controller.nightsAboveBand, 1);
    expect(controller.note, 'just one night');
  });

  test('a run of nights above the band counts all of them', () async {
    final controller = await _load(BreathingFixture.aboveBand());
    controller.breathing.value = const BreathingDay(
      dayKey: healthDayKey,
      events: 47,
      perHour: 7.8,
      band: BreathingBand(low: 2.5, high: 5.5),
      nights7: [
        BreathingNight(dayKey: '2026-11-28', perHour: 6.4),
        BreathingNight(dayKey: '2026-11-29', perHour: 2.1),
        BreathingNight(dayKey: healthDayKey, perHour: 7.8),
      ],
    );

    expect(controller.nightsAboveBand, 2);
    expect(controller.pageState, BreathingPageState.aboveBand);
  });

  test('a night without a value draws the no-data state', () async {
    final controller = await _load(BreathingFixture.noData());

    expect(controller.pageState, BreathingPageState.noData);
    expect(controller.events, isNull);
    expect(controller.perHour, isNull);
    expect(controller.bandLow, 2.5);
    expect(controller.bandHigh, 5.5);
    expect(controller.note, 'wear it tonight');
    expect(controller.bars.where((bar) => bar.hasValue), hasLength(3));
  });

  test('a pending read keeps the loading state', () async {
    final controller = BreathingFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, BreathingPageState.loading);
    expect(controller.status.value, LoadStatus.loading);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(BreathingFixture.failed());

    expect(controller.pageState, BreathingPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a phone with no server setup draws the notice', () async {
    final fixture = BreathingFixture.inBand();
    when(() => fixture.health.fetchBreathing(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/breathing',
      ),
    );
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: BreathingController.noteSlot),
    );
    final controller = BreathingController(
      dayKey: healthDayKey,
      healthMetrics: fixture.health,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    await controller.load();

    expect(controller.pageState, BreathingPageState.failed);
    expect(controller.status.value, LoadStatus.notConfigured);
  });

  test('a failed reload keeps the last good data', () async {
    final fixture = BreathingFixture.inBand();
    final controller = await _load(fixture);
    expect(controller.perHour, 4.2);

    when(() => fixture.health.fetchBreathing(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/breathing',
      ),
    );
    await controller.load();

    expect(controller.pageState, BreathingPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.perHour, 4.2);
    expect(controller.breathing.value?.dayKey, healthDayKey);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(BreathingFixture.offline());

    expect(controller.pageState, BreathingPageState.offline);
    expect(controller.perHour, 4.2);
    expect(controller.note, isNull);
    expect(controller.savedCopyClock, '21:02');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(BreathingFixture.notesFail());

    expect(controller.pageState, BreathingPageState.inBand);
    expect(controller.perHour, 4.2);
    expect(controller.note, isNull);
  });

  test('the info sheet opens over an in-band night', () async {
    final controller = await _load(BreathingFixture.inBand());

    controller.openInfo();
    expect(controller.pageState, BreathingPageState.infoSheet);

    controller.closeInfo();
    expect(controller.pageState, BreathingPageState.inBand);
  });

  test('the chart draws seven nights, oldest first', () async {
    final controller = await _load(BreathingFixture.inBand());
    final bars = controller.bars;

    expect(bars, hasLength(7));
    expect(bars.first.dayKey, '2026-11-24');
    expect(bars.first.weekday, DateTime.tuesday);
    expect(bars.last.dayKey, healthDayKey);
    expect(bars.last.weekday, DateTime.monday);
    expect(bars.last.isLatest, isTrue);
    expect(bars.where((bar) => bar.isLatest), hasLength(1));
    expect(bars.last.perHour, 4.2);
    expect(bars.last.zone, NormalZone.normal);
    expect(bars.first.perHour, 3.9);
  });

  test('a night with no value keeps its row and draws no dot', () async {
    final controller = await _load(BreathingFixture.noData());
    final bars = controller.bars;

    expect(bars, hasLength(7));
    expect(bars.first.hasValue, isTrue);
    expect(bars[1].hasValue, isFalse);
    expect(bars[1].zone, isNull);
    expect(bars[2].hasValue, isTrue);
    expect(bars.last.hasValue, isFalse);
    expect(bars.last.isLatest, isTrue);
  });

  test('moving the day moves the chart', () async {
    final controller = await _load(BreathingFixture.inBand());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.bars.first.dayKey, '2026-11-23');
    expect(controller.bars.last.dayKey, '2026-11-29');
    expect(controller.bars.last.weekday, DateTime.sunday);
    expect(controller.bars.last.isLatest, isTrue);
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = BreathingFixture.inBand();
    final old = Completer<BreathingDay>();
    final fresh = Completer<BreathingDay>();
    when(
      () => fixture.health.fetchBreathing('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchBreathing('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: BreathingController.noteSlot),
    );
    final controller = BreathingController(
      dayKey: '2026-11-30',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const BreathingDay(
        dayKey: '2026-11-29',
        events: 9,
        perHour: 1.9,
        band: BreathingBand(low: 2.5, high: 5.5),
      ),
    );
    await newLoad;
    old.complete(
      const BreathingDay(
        dayKey: '2026-11-30',
        events: 33,
        perHour: 4.2,
        band: BreathingBand(low: 2.5, high: 5.5),
      ),
    );
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.perHour, 1.9);
    expect(controller.breathing.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = BreathingFixture.inBand();
    final old = Completer<BreathingDay>();
    final fresh = Completer<BreathingDay>();
    when(
      () => fixture.health.fetchBreathing('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchBreathing('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: BreathingController.noteSlot),
    );
    final controller = BreathingController(
      dayKey: '2026-11-30',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const BreathingDay(
        dayKey: '2026-11-29',
        perHour: 1.9,
        band: BreathingBand(low: 2.5, high: 5.5),
      ),
    );
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/breathing',
      ),
    );
    await staleLoad;

    expect(controller.breathing.value?.dayKey, '2026-11-29');
    expect(controller.perHour, 1.9);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('retry re-sends the same night and note reads', () async {
    final fixture = BreathingFixture.failed();
    final controller = await _load(fixture);
    expect(controller.pageState, BreathingPageState.failed);

    when(
      () => fixture.health.fetchBreathing(healthDayKey),
    ).thenAnswer((_) async => BreathingFixture.inBand().day!);
    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, BreathingPageState.inBand);
    expect(controller.perHour, 4.2);
    verify(() => fixture.health.fetchBreathing(healthDayKey)).called(3);
    verify(() => fixture.notes.fetchDay(healthDayKey)).called(3);
  });
}
