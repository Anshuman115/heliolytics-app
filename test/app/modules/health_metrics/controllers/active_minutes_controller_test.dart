import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/metric_band.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<ActiveMinutesController> _load(ActiveMinutesFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

ActiveMinutesDay _dayWithTotals(List<int?> totals) => ActiveMinutesDay(
  dayKey: healthDayKey,
  total7: totals.isEmpty ? null : totals.last,
  aim: 150,
  series30: [
    for (var index = 0; index < totals.length; index++)
      ActiveMinutesDayTotal(
        dayKey: '2026-11-${27 + index}',
        total7: totals[index],
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('a week under the aim draws the bars, the gap and the note', () async {
    final controller = await _load(ActiveMinutesFixture.weekVs150());

    expect(controller.pageState, ActiveMinutesPageState.weekVs150);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.period.value, ActiveMinutesPeriod.week);
    expect(controller.total7, 118);
    expect(controller.aim, 150);
    expect(controller.gapToAim, 32);
    expect(controller.aimMet, isFalse);
    expect(controller.showsBody, isTrue);
    expect(controller.note, 'steady week');
    expect(controller.dayLabel, 'MON 30 NOV');
    expect(controller.days7, hasLength(7));
  });

  test('a week at the aim draws the aim met state and its day', () async {
    final controller = await _load(ActiveMinutesFixture.aimMet());

    expect(controller.pageState, ActiveMinutesPageState.aimMet);
    expect(controller.total7, 164);
    expect(controller.gapToAim, isNull);
    expect(controller.aimMetOn, '2026-11-29');
    expect(controller.aimMetWeekday, 'Sunday');
    expect(controller.dayLetter('2026-11-30'), 'M');
    expect(controller.dayLetter('not-a-day'), '');
    expect(controller.note, 'met this week');
  });

  test('the aim is met at the aim and missed one minute below', () async {
    final controller = await _load(ActiveMinutesFixture.weekVs150());

    controller.activeMinutes.value = _dayWithTotals([150]);
    expect(controller.aimMet, isTrue);
    expect(controller.pageState, ActiveMinutesPageState.aimMet);
    expect(controller.gapToAim, isNull);

    controller.activeMinutes.value = _dayWithTotals([149]);
    expect(controller.aimMet, isFalse);
    expect(controller.pageState, ActiveMinutesPageState.weekVs150);
    expect(controller.gapToAim, 1);
  });

  test(
    'the dot bands are met, then close from 80 per cent, then low',
    () async {
      final controller = await _load(ActiveMinutesFixture.weekVs150());
      controller.activeMinutes.value = _dayWithTotals([150, 120, 119, null]);

      final dots = controller.dots30;
      expect(dots, hasLength(30));
      expect(dots[26], HealthMetricBand.met);
      expect(dots[27], HealthMetricBand.close);
      expect(dots[28], HealthMetricBand.low);
      expect(dots[29], isNull);
    },
  );

  test(
    'the stacked bars weight vigorous minutes twice on a fixed scale',
    () async {
      final controller = await _load(ActiveMinutesFixture.weekVs150());

      final bars = controller.bars7;
      expect(bars, hasLength(7));
      expect(bars.last.weighted, 32);
      expect(bars.last.fraction, closeTo(32 / 40, 0.0001));
      expect(bars.last.moderateShare, closeTo(12 / 32, 0.0001));
      expect(bars.last.vigorousShare, closeTo(20 / 32, 0.0001));
      expect(bars[3].weighted, 19);
      expect(bars[3].moderateShare, closeTo(9 / 19, 0.0001));
      expect(bars[3].vigorousShare, closeTo(10 / 19, 0.0001));
      expect(bars.last.isSelectedDay, isTrue);
    },
  );

  test('the day detail draws the weighted number and its figures', () async {
    final controller = await _load(ActiveMinutesFixture.dayDetail());

    expect(controller.pageState, ActiveMinutesPageState.dayDetail);
    expect(controller.period.value, ActiveMinutesPeriod.day);
    expect(controller.moderate, 14);
    expect(controller.vigorous, 9);
    expect(controller.weightedDay, 32);
    expect(controller.fromHrMin, 12);
    expect(controller.hourlyWeighted(controller.hourly.first), 35);
    expect(controller.hourlyWeighted(controller.hourly.last), 12);
    expect(
      controller.hourlyModerateFraction(controller.hourly.first),
      closeTo(9 / 40, 0.0001),
    );
    expect(
      controller.hourlyVigorousFraction(controller.hourly.first),
      closeTo(26 / 40, 0.0001),
    );
    expect(controller.note, 'the run did most');
  });

  test('the range switch moves between the day and the week', () async {
    final controller = await _load(ActiveMinutesFixture.weekVs150());

    controller.selectPeriod(ActiveMinutesPeriod.day);
    expect(controller.pageState, ActiveMinutesPageState.dayDetail);
    expect(controller.showsBody, isTrue);

    controller.selectPeriod(ActiveMinutesPeriod.week);
    expect(controller.pageState, ActiveMinutesPageState.weekVs150);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(ActiveMinutesFixture.failed());

    expect(controller.pageState, ActiveMinutesPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = ActiveMinutesFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, ActiveMinutesPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(ActiveMinutesFixture.offline());

    expect(controller.pageState, ActiveMinutesPageState.offline);
    expect(controller.showsBody, isTrue);
    expect(controller.savedCopyClock, '09:40');
    expect(controller.gapToAim, 41);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(ActiveMinutesFixture.notesFail());

    expect(controller.pageState, ActiveMinutesPageState.weekVs150);
    expect(controller.note, isNull);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(ActiveMinutesFixture.weekVs150());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.dayLabel, 'SUN 29 NOV');

    await controller.previousDay();
    expect(controller.dayKey.value, '2026-11-28');

    await controller.nextDay();
    expect(controller.dayKey.value, '2026-11-29');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = ActiveMinutesFixture.weekVs150();
    final old = Completer<ActiveMinutesDay>();
    final fresh = Completer<ActiveMinutesDay>();
    when(
      () => fixture.metrics.fetchActiveMinutes('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchActiveMinutes('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: ActiveMinutesController.noteSlot),
    );
    final controller = ActiveMinutesController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const ActiveMinutesDay(dayKey: '2026-11-29', total7: 40));
    await newLoad;
    old.complete(const ActiveMinutesDay(dayKey: '2026-11-30', total7: 118));
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.total7, 40);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = ActiveMinutesFixture.weekVs150();
    final old = Completer<ActiveMinutesDay>();
    final fresh = Completer<ActiveMinutesDay>();
    when(
      () => fixture.metrics.fetchActiveMinutes('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchActiveMinutes('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: ActiveMinutesController.noteSlot),
    );
    final controller = ActiveMinutesController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const ActiveMinutesDay(dayKey: '2026-11-29', total7: 40));
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/active-minutes',
      ),
    );
    await staleLoad;

    expect(controller.total7, 40);
    expect(controller.status.value, LoadStatus.ready);
  });
}
