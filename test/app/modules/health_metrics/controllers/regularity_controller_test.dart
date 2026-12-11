import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<RegularityController> _load(RegularityFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void _setIndex(RegularityController controller, int? value) {
  controller.regularity.value = RegularityDay(
    dayKey: healthDayKey,
    index: value,
    nightsUsed: 28,
    minNights: 5,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('the index state draws the number, the band and the note', () async {
    final controller = await _load(RegularityFixture.index());

    expect(controller.pageState, RegularityPageState.scored);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.index, 84);
    expect(controller.band, RegularityBand.regular);
    expect(controller.nightsUsed, 28);
    expect(controller.minNights, 5);
    expect(controller.hasEnoughNights, isTrue);
    expect(controller.usualOnset, '23:05');
    expect(controller.usualWake, '06:50');
    expect(controller.note, 'steady bedtimes');
    expect(controller.savedCopyClock, isNull);
  });

  test('the band cuts are 70 and 50', () async {
    final controller = await _load(RegularityFixture.index());

    _setIndex(controller, 70);
    expect(controller.band, RegularityBand.regular);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 69);
    expect(controller.band, RegularityBand.fair);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 50);
    expect(controller.band, RegularityBand.fair);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 49);
    expect(controller.band, RegularityBand.irregular);
    expect(controller.pageState, RegularityPageState.irregular);

    _setIndex(controller, null);
    expect(controller.band, isNull);
    expect(controller.pageState, RegularityPageState.notEnoughNights);
  });

  test('an irregular index draws the irregular state', () async {
    final controller = await _load(RegularityFixture.irregular());

    expect(controller.pageState, RegularityPageState.irregular);
    expect(controller.index, 41);
    expect(controller.band, RegularityBand.irregular);
    expect(controller.note, 'bedtime moved 3h');
  });

  test('fewer nights than the minimum draws the learning state', () async {
    final controller = await _load(RegularityFixture.notEnoughNights());

    expect(controller.pageState, RegularityPageState.notEnoughNights);
    expect(controller.index, isNull);
    expect(controller.nightsUsed, 3);
    expect(controller.minNights, 5);
    expect(controller.hasEnoughNights, isFalse);
    expect(controller.note, 'learning your rhythm');

    controller.regularity.value = const RegularityDay(
      dayKey: healthDayKey,
      index: 72,
      nightsUsed: 4,
      minNights: 5,
    );
    expect(controller.pageState, RegularityPageState.notEnoughNights);
  });

  test('the bed-and-wake chart anchors on the day', () async {
    final controller = await _load(RegularityFixture.index());
    final bars = controller.bars;

    expect(bars, hasLength(7));
    expect(bars.first.dayKey, '2026-11-24');
    expect(bars.first.weekday, DateTime.tuesday);
    expect(bars.last.dayKey, healthDayKey);
    expect(bars.last.weekday, DateTime.monday);
    expect(bars.where((bar) => bar.isLatest), hasLength(1));
    expect(bars.last.isLatest, isTrue);
    expect(bars.last.fromMinute, 215);
    expect(bars.last.toMinute, 680);
    expect(bars.last.hasSleep, isTrue);
  });

  test('a night with no sleep keeps its row and draws no bar', () async {
    final controller = await _load(RegularityFixture.notEnoughNights());
    final bars = controller.bars;

    expect(bars, hasLength(7));
    expect(bars.take(4).every((bar) => !bar.hasSleep), isTrue);
    expect(bars.skip(4).every((bar) => bar.hasSleep), isTrue);
    expect(bars.last.isLatest, isTrue);
  });

  test('the 30-night strip is one cell per day, oldest first', () async {
    final controller = await _load(RegularityFixture.index());
    final dots = controller.dots;

    expect(dots, hasLength(30));
    expect(dots[0], RegularityBand.fair);
    expect(dots[1], RegularityBand.regular);
    expect(dots[2], RegularityBand.irregular);
    expect(dots[3], RegularityBand.fair);
    expect(dots[4], RegularityBand.regular);
    expect(dots[29], RegularityBand.regular);
  });

  test('a night the server did not score keeps its cell empty', () async {
    final controller = await _load(RegularityFixture.notEnoughNights());
    final dots = controller.dots;

    expect(dots, hasLength(30));
    expect(dots.take(27).every((band) => band == null), isTrue);
    expect(dots[27], RegularityBand.irregular);
    expect(dots[28], RegularityBand.fair);
    expect(dots[29], RegularityBand.regular);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(RegularityFixture.failed());

    expect(controller.pageState, RegularityPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = RegularityFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, RegularityPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(RegularityFixture.offline());

    expect(controller.pageState, RegularityPageState.offline);
    expect(controller.index, 84);
    expect(controller.note, isNull);
    expect(controller.savedCopyClock, '09:40');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(RegularityFixture.notesFail());

    expect(controller.pageState, RegularityPageState.scored);
    expect(controller.note, isNull);
  });

  test('moving the day moves the chart and the strip', () async {
    final controller = await _load(RegularityFixture.index());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.bars.last.dayKey, '2026-11-29');
    expect(controller.bars.last.weekday, DateTime.sunday);
    expect(controller.dots, hasLength(30));
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = RegularityFixture.index();
    final old = Completer<RegularityDay>();
    final fresh = Completer<RegularityDay>();
    when(
      () => fixture.health.fetchRegularity('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchRegularity('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: RegularityController.noteSlot),
    );
    final controller = RegularityController(
      dayKey: '2026-11-30',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const RegularityDay(
        dayKey: '2026-11-29',
        index: 80,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    await newLoad;
    old.complete(
      const RegularityDay(
        dayKey: '2026-11-30',
        index: 30,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.index, 80);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = RegularityFixture.index();
    final old = Completer<RegularityDay>();
    final fresh = Completer<RegularityDay>();
    when(
      () => fixture.health.fetchRegularity('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.health.fetchRegularity('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: RegularityController.noteSlot),
    );
    final controller = RegularityController(
      dayKey: '2026-11-30',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const RegularityDay(
        dayKey: '2026-11-29',
        index: 80,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/regularity',
      ),
    );
    await staleLoad;

    expect(controller.regularity.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });
}
