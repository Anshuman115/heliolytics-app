import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<CompareController> _load(CompareFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => registerFallbackValue(CompareRange.month));

  tearDown(resetGetx);

  test('the overlaid state draws the count, the link and the note', () async {
    final controller = await _load(CompareFixture.overlaid());

    expect(controller.pageState, ComparePageState.overlaid);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.metricA.value, 'hrv');
    expect(controller.metricB.value, 'sleepScore');
    expect(controller.range.value, CompareRange.month);
    expect(controller.sharedDays, 30);
    expect(controller.movedTogetherDays, 23);
    expect(controller.movedTogetherShare, closeTo(23 / 30, 1e-9));
    expect(controller.link, CompareLink.strong);
    expect(controller.hasOverlap, isTrue);
    expect(controller.note, 'often move together');
    expect(controller.savedCopyClock, isNull);
  });

  test('the swap action flips the two metrics and reads them again', () async {
    final fixture = CompareFixture.overlaid();
    final controller = fixture.put();
    await controller.load();

    await controller.swap();

    expect(controller.metricA.value, 'sleepScore');
    expect(controller.metricB.value, 'hrv');
    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'sleepScore',
        metricB: 'hrv',
        range: CompareRange.month,
      ),
    ).called(1);
  });

  test('a pair without the served count leaves the hero empty', () async {
    final controller = await _load(CompareFixture.overlaid());

    controller.compare.value = const CompareSeries(
      range: 'month',
      metrics: ['hrv', 'sleepScore'],
      sharedDays: 30,
      series: [
        CompareDay(
          dayKey: '2026-11-30',
          a: 51,
          b: 70,
          state: CompareDayState.together,
        ),
      ],
    );

    expect(controller.pageState, ComparePageState.overlaid);
    expect(controller.movedTogetherDays, isNull);
    expect(controller.movedTogetherShare, isNull);
    expect(controller.link, isNull);
  });

  test('the axis is one day per period day, oldest first', () async {
    final controller = await _load(CompareFixture.overlaid());
    final axis = controller.axisDays;

    expect(axis, hasLength(30));
    expect(axis.first, '2026-11-01');
    expect(axis.last, '2026-11-30');

    final dots = controller.dotStates;
    expect(dots, hasLength(30));
    expect(dots.first, CompareDayState.together);
    expect(dots.last, CompareDayState.together);
    expect(dots.where((state) => state == null), isEmpty);
    expect(
      dots.where((state) => state == CompareDayState.together),
      hasLength(24),
    );
    expect(dots.where((state) => state == CompareDayState.mixed), hasLength(4));
    expect(dots.where((state) => state == CompareDayState.apart), hasLength(2));
  });

  test('a shorter period draws only its days', () async {
    final controller = await _load(CompareFixture.overlaid());

    await controller.setRange(CompareRange.week);

    expect(controller.axisDays, hasLength(7));
    expect(controller.axisDays.first, '2026-11-24');
    expect(controller.dotStates, hasLength(7));
  });

  test('a day the server did not send keeps an empty dot', () async {
    final controller = await _load(CompareFixture.overlaid());

    await controller.setRange(CompareRange.year);

    expect(controller.axisDays, hasLength(365));
    expect(controller.dotStates, hasLength(365));
    expect(
      controller.dotStates.take(335).every((state) => state == null),
      isTrue,
    );
    expect(controller.dotStates.last, CompareDayState.together);
  });

  test(
    'the picker lists every metric but the first, with its values',
    () async {
      final controller = await _load(CompareFixture.overlaid());

      expect(controller.pickerRows, [
        'sleepScore',
        'restingHr',
        'stressAvg',
        'steps',
        'energy',
        'regularity',
      ]);
      expect(controller.pickerValue('sleepScore'), 78);
      expect(controller.pickerValue('restingHr'), 54);
      expect(controller.pickerValue('stressAvg'), 32);
      expect(controller.pickerValue('steps'), 11240);
      expect(controller.pickerValue('energy'), 62);
      expect(controller.pickerValue('regularity'), 84);
    },
  );

  test('the picker sheet state is the open flag', () async {
    final controller = await _load(CompareFixture.overlaid());

    controller.openPicker();
    expect(controller.pickerOpen.value, isTrue);
    expect(controller.pageState, ComparePageState.pickingSecond);
    expect(controller.note, 'often move together');

    controller.closePicker();
    expect(controller.pageState, ComparePageState.overlaid);
  });

  test('picking the second metric closes the sheet and reads again', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    controller.openPicker();

    await controller.pickSecond('steps');

    expect(controller.metricB.value, 'steps');
    expect(controller.pickerOpen.value, isFalse);
    expect(controller.pageState, ComparePageState.overlaid);
    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'hrv',
        metricB: 'steps',
        range: CompareRange.month,
      ),
    ).called(1);
  });

  test('picking the metric already chosen only closes the sheet', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    controller.openPicker();
    clearInteractions(fixture.metricSeries);

    await controller.pickSecond('sleepScore');

    expect(controller.pickerOpen.value, isFalse);
    expect(controller.pageState, ComparePageState.overlaid);
    verifyNever(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: any(named: 'range'),
      ),
    );
  });

  test('a new period reads again, the same period does not', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    clearInteractions(fixture.metricSeries);

    await controller.setRange(CompareRange.month);
    verifyNever(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: any(named: 'range'),
      ),
    );

    await controller.setRange(CompareRange.sixMonths);
    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'hrv',
        metricB: 'sleepScore',
        range: CompareRange.sixMonths,
      ),
    ).called(1);
  });

  test('no shared day draws the no-overlap state', () async {
    final controller = await _load(CompareFixture.noOverlap());

    expect(controller.pageState, ComparePageState.noOverlap);
    expect(controller.metricB.value, 'vo2max');
    expect(controller.hasOverlap, isFalse);
    expect(controller.sharedDays, 0);
    expect(controller.movedTogetherDays, isNull);
    expect(controller.movedTogetherShare, isNull);
    expect(controller.link, isNull);
    expect(controller.note, 'VO2 needs a workout');
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(CompareFixture.failed());

    expect(controller.pageState, ComparePageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.note, isNull);
  });

  test('a pending request keeps the loading state', () async {
    final controller = CompareFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, ComparePageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(CompareFixture.offline());

    expect(controller.pageState, ComparePageState.offline);
    expect(controller.movedTogetherDays, 22);
    expect(controller.sharedDays, 29);
    expect(controller.note, isNull);
    expect(controller.savedCopyClock, '09:40');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(CompareFixture.notesFail());

    expect(controller.pageState, ComparePageState.overlaid);
    expect(controller.note, isNull);
  });

  test('a failed day read hides only the day-metric rows', () async {
    final controller = await _load(CompareFixture.pickerDayFails());

    expect(controller.pageState, ComparePageState.overlaid);
    expect(controller.pickerValue('sleepScore'), isNull);
    expect(controller.pickerValue('restingHr'), isNull);
    expect(controller.pickerValue('stressAvg'), isNull);
    expect(controller.pickerValue('steps'), isNull);
    expect(controller.pickerValue('energy'), 62);
    expect(controller.pickerValue('regularity'), 84);
  });

  test('retry after a failure reads the pair again', () async {
    final fixture = CompareFixture.failed();
    final controller = await _load(fixture);
    expect(controller.pageState, ComparePageState.failed);

    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: any(named: 'range'),
      ),
    ).thenAnswer((_) async => penCompareSeries());

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, ComparePageState.overlaid);
    expect(controller.movedTogetherDays, 23);
  });

  test('a slow first period never replaces the newer one', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    final slow = Completer<CompareSeries>();
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: CompareRange.week,
      ),
    ).thenAnswer((_) => slow.future);
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: CompareRange.year,
      ),
    ).thenAnswer(
      (_) async => const CompareSeries(
        range: 'year',
        metrics: ['hrv', 'sleepScore'],
        sharedDays: 365,
        movedTogetherDays: 210,
        link: CompareLink.some,
      ),
    );

    final staleLoad = controller.setRange(CompareRange.week);
    final freshLoad = controller.setRange(CompareRange.year);
    await freshLoad;
    slow.complete(penCompareSeries());
    await staleLoad;

    expect(controller.range.value, CompareRange.year);
    expect(controller.compare.value?.range, 'year');
    expect(controller.link, CompareLink.some);
    expect(controller.pageState, ComparePageState.overlaid);
  });

  test('a slow first pick never replaces the newer one', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    final slow = Completer<CompareSeries>();
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: 'stressAvg',
        range: any(named: 'range'),
      ),
    ).thenAnswer((_) => slow.future);
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: 'energy',
        range: any(named: 'range'),
      ),
    ).thenAnswer(
      (_) async => const CompareSeries(
        range: 'month',
        metrics: ['hrv', 'energy'],
        sharedDays: 30,
        movedTogetherDays: 12,
        link: CompareLink.some,
      ),
    );

    final stalePick = controller.pickSecond('stressAvg');
    final freshPick = controller.pickSecond('energy');
    await freshPick;
    slow.complete(penCompareSeries());
    await stalePick;

    expect(controller.metricB.value, 'energy');
    expect(controller.compare.value?.metrics, ['hrv', 'energy']);
    expect(controller.movedTogetherDays, 12);
    expect(controller.pageState, ComparePageState.overlaid);
  });

  test('a late failure for an old period leaves the new one ready', () async {
    final fixture = CompareFixture.overlaid();
    final controller = await _load(fixture);
    final slow = Completer<CompareSeries>();
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: CompareRange.week,
      ),
    ).thenAnswer((_) => slow.future);
    when(
      () => fixture.metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: CompareRange.year,
      ),
    ).thenAnswer(
      (_) async => const CompareSeries(
        range: 'year',
        metrics: ['hrv', 'sleepScore'],
        sharedDays: 365,
        movedTogetherDays: 210,
        link: CompareLink.some,
      ),
    );

    final staleLoad = controller.setRange(CompareRange.week);
    final freshLoad = controller.setRange(CompareRange.year);
    await freshLoad;
    slow.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/compare',
      ),
    );
    await staleLoad;

    expect(controller.compare.value?.range, 'year');
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, ComparePageState.overlaid);
  });
}
