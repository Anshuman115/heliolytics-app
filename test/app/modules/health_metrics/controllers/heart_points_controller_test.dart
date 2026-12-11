import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/metric_band.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<HeartPointsController> _load(HeartPointsFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

HeartPointsDay _dayWithTotals(List<int?> totals) => HeartPointsDay(
  dayKey: healthDayKey,
  total7: totals.isEmpty ? null : totals.last,
  aim: 100,
  series30: [
    for (var index = 0; index < totals.length; index++)
      HeartPointsDayTotal(
        dayKey: '2026-11-${27 + index}',
        total7: totals[index],
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('the week total draws the bars, the gap and the note', () async {
    final controller = await _load(HeartPointsFixture.sevenDayTotal());

    expect(controller.pageState, HeartPointsPageState.sevenDayTotal);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.total7, 86);
    expect(controller.aim, 100);
    expect(controller.points, 12);
    expect(controller.gapToAim, 14);
    expect(controller.aimMet, isFalse);
    expect(controller.showsBody, isTrue);
    expect(controller.note, 'nearly there');
    expect(controller.days7, hasLength(7));
    expect(controller.dropOffDay?.dayKey, '2026-11-24');
    expect(controller.dropOffDay?.points, 12);
  });

  test(
    'the bars are sized on the fixed 25 point scale and mark the day',
    () async {
      final controller = await _load(HeartPointsFixture.sevenDayTotal());

      final bars = controller.bars7;
      expect(bars, hasLength(7));
      expect(bars[5].points, 21);
      expect(bars[5].fraction, closeTo(21 / 25, 0.0001));
      expect(bars[0].fraction, closeTo(12 / 25, 0.0001));
      expect(bars.last.isSelectedDay, isTrue);
      expect(bars.first.isSelectedDay, isFalse);
    },
  );

  test('the drop off day carries its weekday and points', () async {
    final controller = await _load(HeartPointsFixture.sevenDayTotal());

    expect(controller.dropOffWeekday, 'Tue');
    expect(controller.dayLetter('2026-11-30'), 'M');
    expect(controller.dayLetter('not-a-day'), '');
  });

  test('the sources sheet opens over the week and closes again', () async {
    final controller = await _load(HeartPointsFixture.detail());

    expect(controller.pageState, HeartPointsPageState.detail);
    expect(controller.showsBody, isTrue);
    expect(controller.sources, hasLength(4));
    expect(
      controller.sources.fold<int>(0, (sum, source) => sum + source.points),
      86,
    );
    expect(controller.note, 'nearly there');

    controller.closeSources();
    expect(controller.pageState, HeartPointsPageState.sevenDayTotal);

    controller.openSources();
    expect(controller.pageState, HeartPointsPageState.detail);
  });

  test('a week with no points draws the empty state', () async {
    final controller = await _load(HeartPointsFixture.noneYet());

    expect(controller.pageState, HeartPointsPageState.noneYet);
    expect(controller.showsBody, isFalse);
    expect(controller.total7, 0);
    expect(controller.gapToAim, 100);
    expect(controller.note, 'a brisk walk counts');
  });

  test(
    'the dot bands are met, then close from 80 per cent, then low',
    () async {
      final controller = await _load(HeartPointsFixture.sevenDayTotal());
      controller.heartPoints.value = _dayWithTotals([100, 80, 79, null]);

      final dots = controller.dots30;
      expect(dots, hasLength(30));
      expect(dots[26], HealthMetricBand.met);
      expect(dots[27], HealthMetricBand.close);
      expect(dots[28], HealthMetricBand.low);
      expect(dots[29], isNull);
    },
  );

  test('the aim is met at the aim and missed one point below', () async {
    final controller = await _load(HeartPointsFixture.sevenDayTotal());

    controller.heartPoints.value = _dayWithTotals([100]);
    expect(controller.aimMet, isTrue);
    expect(controller.gapToAim, isNull);

    controller.heartPoints.value = _dayWithTotals([99]);
    expect(controller.aimMet, isFalse);
    expect(controller.gapToAim, 1);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(HeartPointsFixture.failed());

    expect(controller.pageState, HeartPointsPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = HeartPointsFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, HeartPointsPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(HeartPointsFixture.offline());

    expect(controller.pageState, HeartPointsPageState.offline);
    expect(controller.showsBody, isTrue);
    expect(controller.savedCopyClock, '09:40');
    expect(controller.gapToAim, 26);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(HeartPointsFixture.notesFail());

    expect(controller.pageState, HeartPointsPageState.sevenDayTotal);
    expect(controller.note, isNull);
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = HeartPointsFixture.sevenDayTotal();
    final old = Completer<HeartPointsDay>();
    final fresh = Completer<HeartPointsDay>();
    when(
      () => fixture.metrics.fetchHeartPoints('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchHeartPoints('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: HeartPointsController.noteSlot),
    );
    final controller = HeartPointsController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    controller.dayKey.value = '2026-11-29';
    final newLoad = controller.load();
    fresh.complete(
      const HeartPointsDay(dayKey: '2026-11-29', total7: 40, aim: 100),
    );
    await newLoad;
    old.complete(
      const HeartPointsDay(dayKey: '2026-11-30', total7: 86, aim: 100),
    );
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.total7, 40);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = HeartPointsFixture.sevenDayTotal();
    final old = Completer<HeartPointsDay>();
    final fresh = Completer<HeartPointsDay>();
    when(
      () => fixture.metrics.fetchHeartPoints('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchHeartPoints('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: HeartPointsController.noteSlot),
    );
    final controller = HeartPointsController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    controller.dayKey.value = '2026-11-29';
    final newLoad = controller.load();
    fresh.complete(
      const HeartPointsDay(dayKey: '2026-11-29', total7: 40, aim: 100),
    );
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/heart-points',
      ),
    );
    await staleLoad;

    expect(controller.total7, 40);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late note for an old day is dropped', () async {
    final fixture = HeartPointsFixture.sevenDayTotal();
    final oldNotes = Completer<DayNotes>();
    when(
      () => fixture.notes.fetchDay('2026-11-30'),
    ).thenAnswer((_) => oldNotes.future);
    when(() => fixture.notes.fetchDay('2026-11-29')).thenAnswer(
      (_) async => healthNotes('fresh', slot: HeartPointsController.noteSlot),
    );
    when(() => fixture.metrics.fetchHeartPoints(any())).thenAnswer(
      (_) async => const HeartPointsDay(dayKey: healthDayKey, total7: 40),
    );
    final controller = HeartPointsController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    controller.dayKey.value = '2026-11-29';
    final newLoad = controller.load();
    oldNotes.complete(
      healthNotes('stale', slot: HeartPointsController.noteSlot),
    );
    await staleLoad;
    await newLoad;

    expect(controller.note, 'fresh');
  });
}
