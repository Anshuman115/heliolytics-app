import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

void _stubTrend(RegularityFixture fixture, YearTrend trend, {String? to}) {
  if (to == null) {
    when(
      () => fixture.series.fetchYearTrend('regularity'),
    ).thenAnswer((_) async => trend);
  } else {
    when(
      () => fixture.series.fetchYearTrend('regularity', to: to),
    ).thenAnswer((_) async => trend);
  }
}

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

  setUpAll(() => registerFallbackValue(NavTab.today));
  tearDown(resetGetx);

  test('the index state draws the number and the note', () async {
    final controller = await _load(RegularityFixture.index());

    expect(controller.pageState, RegularityPageState.scored);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.index, 84);
    expect(controller.nightsUsed, 28);
    expect(controller.minNights, 5);
    expect(controller.hasEnoughNights, isTrue);
    expect(controller.usualOnset, '23:05');
    expect(controller.usualWake, '06:50');
    expect(controller.note, 'steady bedtimes');
    expect(controller.savedCopyClock, isNull);
  });

  test('the strip cuts are 70 and 50 and never judge the hero', () async {
    final controller = await _load(RegularityFixture.index());

    _setIndex(controller, 70);
    expect(RegularityBand.fromScore(70), RegularityBand.regular);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 69);
    expect(RegularityBand.fromScore(69), RegularityBand.fair);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 50);
    expect(RegularityBand.fromScore(50), RegularityBand.fair);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, 49);
    expect(RegularityBand.fromScore(49), RegularityBand.irregular);
    expect(controller.pageState, RegularityPageState.scored);

    _setIndex(controller, null);
    expect(RegularityBand.fromScore(null), isNull);
    expect(controller.pageState, RegularityPageState.scored);
    expect(controller.hasEnoughNights, isTrue);
  });

  test(
    'enough nights with no comparable minutes keeps the scored state',
    () async {
      final controller = await _load(RegularityFixture.index());

      controller.regularity.value = const RegularityDay(
        dayKey: healthDayKey,
        nightsUsed: 5,
        minNights: 5,
        usual: RegularityUsual(onset: '23:05', wake: '06:50'),
      );

      expect(controller.pageState, RegularityPageState.scored);
      expect(controller.index, isNull);
      expect(controller.hasEnoughNights, isTrue);
    },
  );

  test('a low index keeps the scored state without a hero judgement', () async {
    final controller = await _load(RegularityFixture.irregular());

    expect(controller.pageState, RegularityPageState.scored);
    expect(controller.index, 41);
    expect(controller.hasEnoughNights, isTrue);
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
    expect(bars.last.fromMinute, 119);
    expect(bars.last.toMinute, 584);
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
    expect(dots[2], RegularityBand.fair);
    expect(dots[3], RegularityBand.regular);
    expect(dots[4], RegularityBand.regular);
    expect(dots[29], RegularityBand.regular);
  });

  test('a night the server did not score keeps its cell empty', () async {
    final controller = await _load(RegularityFixture.notEnoughNights());
    final dots = controller.dots;

    expect(dots, hasLength(30));
    expect(dots.take(27).every((band) => band == null), isTrue);
    expect(dots[27], RegularityBand.regular);
    expect(dots[28], RegularityBand.regular);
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
      series: fixture.series,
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
      series: fixture.series,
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

  test(
    'a same-day retry keeps the newer reply when the older lands last',
    () async {
      final fixture = RegularityFixture.index();
      final older = Completer<RegularityDay>();
      final newer = Completer<RegularityDay>();
      final olderNotes = Completer<DayNotes>();
      var healthCalls = 0;
      var noteCalls = 0;
      when(() => fixture.health.fetchRegularity(healthDayKey)).thenAnswer((_) {
        healthCalls++;
        return healthCalls == 1 ? older.future : newer.future;
      });
      when(() => fixture.notes.fetchDay(healthDayKey)).thenAnswer((_) {
        noteCalls++;
        return noteCalls == 1
            ? olderNotes.future
            : Future.value(
                healthNotes('new note', slot: RegularityController.noteSlot),
              );
      });
      final controller = RegularityController(
        dayKey: healthDayKey,
        healthMetrics: fixture.health,
        series: fixture.series,
        notes: fixture.notes,
        connectivity: fixture.connectivity,
      );

      final firstLoad = controller.load();
      final retryLoad = controller.load();
      newer.complete(
        const RegularityDay(
          dayKey: healthDayKey,
          index: 80,
          nightsUsed: 28,
          minNights: 5,
        ),
      );
      await retryLoad;
      expect(controller.index, 80);
      expect(controller.note, 'new note');

      older.complete(
        const RegularityDay(
          dayKey: healthDayKey,
          index: 30,
          nightsUsed: 28,
          minNights: 5,
        ),
      );
      olderNotes.complete(
        healthNotes('old note', slot: RegularityController.noteSlot),
      );
      await firstLoad;

      expect(controller.index, 80);
      expect(controller.note, 'new note');
      expect(controller.status.value, LoadStatus.ready);
    },
  );

  test('A to B to A keeps the last A when the first A lands last', () async {
    final fixture = RegularityFixture.index();
    final firstA = Completer<RegularityDay>();
    final bReply = Completer<RegularityDay>();
    final lastA = Completer<RegularityDay>();
    final aNotes = <Completer<DayNotes>>[];
    var aHealthCalls = 0;
    when(() => fixture.health.fetchRegularity('2026-11-30')).thenAnswer((_) {
      aHealthCalls++;
      return aHealthCalls == 1 ? firstA.future : lastA.future;
    });
    when(
      () => fixture.health.fetchRegularity('2026-11-29'),
    ).thenAnswer((_) => bReply.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer((invocation) {
      final key = invocation.positionalArguments.single as String;
      final completer = Completer<DayNotes>();
      aNotes.add(completer);
      if (key == '2026-11-30' && aNotes.length >= 2) {
        completer.complete(
          healthNotes('last A note', slot: RegularityController.noteSlot),
        );
      } else if (key == '2026-11-29') {
        completer.complete(
          healthNotes('B note', slot: RegularityController.noteSlot),
        );
      }
      return completer.future;
    });
    final controller = RegularityController(
      dayKey: '2026-11-30',
      healthMetrics: fixture.health,
      series: fixture.series,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final firstLoad = controller.load();
    final bLoad = controller.setDay('2026-11-29');
    bReply.complete(
      const RegularityDay(
        dayKey: '2026-11-29',
        index: 70,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    await bLoad;
    expect(controller.index, 70);

    final lastALoad = controller.setDay('2026-11-30');
    lastA.complete(
      const RegularityDay(
        dayKey: '2026-11-30',
        index: 88,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    await lastALoad;
    expect(controller.index, 88);
    expect(controller.note, 'last A note');

    firstA.complete(
      const RegularityDay(
        dayKey: '2026-11-30',
        index: 30,
        nightsUsed: 28,
        minNights: 5,
      ),
    );
    if (aNotes.isNotEmpty) {
      aNotes.first.complete(
        healthNotes('first A note', slot: RegularityController.noteSlot),
      );
    }
    await firstLoad;

    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.index, 88);
    expect(controller.note, 'last A note');
    expect(controller.status.value, LoadStatus.ready);
  });

  test(
    'the page opens on the week and ignores the unserved Day tile',
    () async {
      final fixture = RegularityFixture.index();
      final controller = await _load(fixture);

      expect(controller.period.value, RegularityPeriod.week);

      await controller.selectPeriod(RegularityPeriod.day);

      expect(controller.period.value, RegularityPeriod.week);
      expect(controller.pageState, RegularityPageState.scored);
      verifyNever(() => fixture.series.fetchYearTrend(any()));
      verifyNever(
        () => fixture.series.fetchYearTrend(any(), to: any(named: 'to')),
      );
    },
  );

  test('the month draws the 30-night series and leaves unscored nights '
      'blank', () async {
    final fixture = RegularityFixture.index();
    final controller = await _load(fixture);
    controller.regularity.value = const RegularityDay(
      dayKey: healthDayKey,
      index: 80,
      nightsUsed: 3,
      series30: [
        RegularityNightScore(dayKey: '2026-10-30', score: 99),
        RegularityNightScore(dayKey: '2026-11-10', score: 80),
        RegularityNightScore(dayKey: '2026-11-29', score: 60),
        RegularityNightScore(dayKey: '2026-11-30'),
      ],
    );

    await controller.selectPeriod(RegularityPeriod.month);

    final values = controller.rangeValues;
    expect(values, hasLength(30));
    expect(values.whereType<double>(), [80, 60]);
    expect(values[9], 80);
    expect(values[28], 60);
    expect(values[29], isNull);
    expect(controller.rangeStart, '2026-11-01');
    expect(controller.rangeEnd, healthDayKey);
    expect(controller.rangeWithData, 2);
    expect(controller.rangeAverage, 70);
    expect(controller.pageState, RegularityPageState.rangeScored);
    verifyNever(() => fixture.series.fetchYearTrend(any()));
    verifyNever(
      () => fixture.series.fetchYearTrend(any(), to: any(named: 'to')),
    );

    controller.regularity.value = const RegularityDay(dayKey: healthDayKey);
    expect(controller.pageState, RegularityPageState.rangeEmpty);
  });

  test('6M and Y read the yearly trend once and keep its gaps', () async {
    final fixture = RegularityFixture.index();
    _stubTrend(
      fixture,
      healthRegularityTrend(40, gaps: {20, 39}),
      to: healthDayKey,
    );
    final controller = await _load(fixture);

    await controller.selectPeriod(RegularityPeriod.sixMonths);

    verify(
      () => fixture.series.fetchYearTrend('regularity', to: healthDayKey),
    ).called(1);
    final values = controller.rangeValues;
    expect(values, hasLength(26));
    expect(values.first, 74);
    expect(values[6], isNull);
    expect(values[24], 98);
    expect(values.last, isNull);
    expect(controller.rangeWithData, 24);
    expect(controller.rangeAverage, 86);
    expect(controller.rangeStart, '2026-06-08');
    expect(controller.rangeEnd, healthDayKey);
    expect(controller.pageState, RegularityPageState.rangeScored);

    await controller.selectPeriod(RegularityPeriod.year);

    expect(controller.rangeValues, hasLength(40));
    expect(controller.rangeWithData, 38);
    expect(controller.rangeAverage, 79);
    verifyNoMoreInteractions(fixture.series);
  });

  test('a trend with no scored week is empty, never zero bars', () async {
    final fixture = RegularityFixture.index();
    _stubTrend(
      fixture,
      healthRegularityTrend(3, gaps: {0, 1, 2}),
      to: healthDayKey,
    );
    final controller = await _load(fixture);

    await controller.selectPeriod(RegularityPeriod.year);

    expect(controller.rangeValues, everyElement(isNull));
    expect(controller.rangeAverage, isNull);
    expect(controller.pageState, RegularityPageState.rangeEmpty);
  });

  test(
    'today reads the current trend and an earlier day names its end',
    () async {
      final fixture = RegularityFixture.index();
      final controller = await _load(fixture);
      _stubTrend(fixture, healthRegularityTrend(30));
      await controller.setDay(todayDayKey());

      await controller.selectPeriod(RegularityPeriod.sixMonths);

      verify(() => fixture.series.fetchYearTrend('regularity')).called(1);
      verifyNever(
        () => fixture.series.fetchYearTrend(any(), to: any(named: 'to')),
      );
    },
  );

  test('a failed trend read can be retried', () async {
    final fixture = RegularityFixture.index();
    var calls = 0;
    when(
      () => fixture.series.fetchYearTrend('regularity', to: healthDayKey),
    ).thenAnswer((_) async {
      if (calls++ == 0) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/metrics/regularity/trend',
        );
      }
      return healthRegularityTrend(30);
    });
    final controller = await _load(fixture);

    await controller.selectPeriod(RegularityPeriod.sixMonths);
    expect(controller.pageState, RegularityPageState.failed);
    expect(controller.rangeValues, isEmpty);

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, RegularityPageState.rangeScored);
    expect(controller.rangeValues, hasLength(26));
  });

  test(
    'a late trend reply for an old day never replaces the new day',
    () async {
      final fixture = RegularityFixture.index();
      final old = Completer<YearTrend>();
      final fresh = Completer<YearTrend>();
      when(
        () => fixture.series.fetchYearTrend('regularity', to: '2026-11-30'),
      ).thenAnswer((_) => old.future);
      when(
        () => fixture.series.fetchYearTrend('regularity', to: '2026-11-29'),
      ).thenAnswer((_) => fresh.future);
      final controller = await _load(fixture);

      final oldRead = controller.selectPeriod(RegularityPeriod.sixMonths);
      final move = controller.setDay('2026-11-29');
      fresh.complete(healthRegularityTrend(10));
      await move;
      old.complete(healthRegularityTrend(5));
      await oldRead;

      expect(controller.trend.value?.points, hasLength(10));
      expect(controller.trendStatus.value, LoadStatus.ready);
    },
  );

  test('the neighbours open Sleep and Stress for the day on screen', () async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    final controller = await _load(RegularityFixture.index());
    await controller.setDay('2026-11-12');

    controller.openSleep();
    controller.openStress();

    verify(
      () => shell.open(NavTab.trends, metric: 'sleep', dayKey: '2026-11-12'),
    ).called(1);
    verify(
      () => shell.open(NavTab.trends, metric: 'stress', dayKey: '2026-11-12'),
    ).called(1);
  });
}
