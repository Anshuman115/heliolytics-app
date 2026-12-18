import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';
import '../../../../support/display_prefs.dart';

Future<StepsController> _load(StepsFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

StepsDayTotal _total(String dayKey, int steps) =>
    StepsDayTotal(dayKey: dayKey, steps: steps);

void _stubHistory(StepsFixture fixture, List<DayMetric> days) {
  when(
    () => fixture.metrics.fetchRange(
      from: any(named: 'from'),
      to: any(named: 'to'),
    ),
  ).thenAnswer((_) async => days);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => registerFallbackValue(NavTab.today));
  tearDown(resetGetx);

  test('a day ahead of usual draws the bars and the ahead chip', () async {
    final controller = await _load(StepsFixture.hourlyBars());

    expect(controller.pageState, StepsPageState.hourlyBars);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.total, 7480);
    expect(controller.chip, StepsChip.ahead);
    expect(controller.asOfClock, '15:10');
    expect(controller.percentOfGoal, 75);
    expect(controller.usualFraction, closeTo(0.61, 0.0001));
    expect(controller.note, 'ahead of usual');
    expect(controller.dayLabel, 'MON 30 NOV');
  });

  test('the bars mark the peak, the current hour and the future', () async {
    final controller = await _load(StepsFixture.hourlyBars());

    final bars = controller.bars;
    expect(bars.length, 24);
    expect(bars[7].tone, StepsBarTone.peak);
    expect(bars[7].height, StepsController.chartHeight);
    expect(bars[8].tone, StepsBarTone.past);
    expect(bars[8].height, closeTo(10, 0.5));
    expect(bars[15].tone, StepsBarTone.current);
    expect(bars[15].height, StepsController.zeroBarHeight);
    expect(bars[16].tone, StepsBarTone.future);
    expect(bars[16].height, StepsController.futureBarHeight);
  });

  test('the busiest hour fills the strip however few steps it holds', () async {
    final controller = await _load(StepsFixture.hourlyBars());
    controller.steps.value = StepsDay(
      dayKey: healthDayKey,
      hourly: List.generate(
        24,
        (hour) => switch (hour) {
          9 => 200,
          11 => 521,
          _ => 0,
        },
      ),
      goal: 10000,
      usualByNow: 6100,
      asOfAt: healthIst(15, 10),
    );

    final bars = controller.bars;
    expect(bars[11].height, StepsController.chartHeight);
    expect(
      bars[9].height,
      closeTo(200 / 521 * StepsController.chartHeight, 0.01),
    );
  });

  test('a met goal wins over the usual count', () async {
    final controller = await _load(StepsFixture.goalMet());

    expect(controller.pageState, StepsPageState.goalMet);
    expect(controller.chip, StepsChip.goalMet);
    expect(controller.goalMetClock, '18:32');
    expect(controller.bars[18].tone, StepsBarTone.peak);
    expect(controller.bars[7].tone, StepsBarTone.peak);
  });

  test('a day behind usual marks no peak hour', () async {
    final controller = await _load(StepsFixture.behindUsual());

    expect(controller.pageState, StepsPageState.behindUsual);
    expect(controller.chip, StepsChip.behindUsual);
    expect(controller.bars[12].tone, StepsBarTone.past);
    expect(controller.note, 'a short walk helps');
  });

  test('a total at the goal has met it, and at the usual is ahead', () async {
    final controller = await _load(StepsFixture.hourlyBars());
    controller.steps.value = const StepsDay(
      dayKey: healthDayKey,
      goal: 10000,
      usualByNow: 6100,
    );

    controller.metric.value = const DayMetric(
      dayKey: healthDayKey,
      steps: 10000,
    );
    expect(controller.chip, StepsChip.goalMet);
    expect(controller.pageState, StepsPageState.goalMet);

    controller.metric.value = const DayMetric(
      dayKey: healthDayKey,
      steps: 6099,
    );
    expect(controller.chip, StepsChip.behindUsual);
    expect(controller.pageState, StepsPageState.behindUsual);

    controller.metric.value = const DayMetric(
      dayKey: healthDayKey,
      steps: 6100,
    );
    expect(controller.chip, StepsChip.ahead);
    expect(controller.pageState, StepsPageState.hourlyBars);
  });

  test('a day with no steps or no total draws the empty page', () async {
    final none = await _load(StepsFixture.noSteps());
    expect(none.pageState, StepsPageState.noSteps);
    expect(none.note, 'strap off today?');

    final controller = await _load(StepsFixture.hourlyBars());
    controller.metric.value = const DayMetric(dayKey: healthDayKey);
    expect(controller.pageState, StepsPageState.noSteps);
  });

  test('a day with no saved goal has no fill, percent or usual mark', () async {
    final controller = await _load(StepsFixture.hourlyBars());
    controller.steps.value = const StepsDay(
      dayKey: healthDayKey,
      hourly: [0, 0, 0, 0, 0, 0, 120],
      asOfAt: null,
    );

    expect(controller.goal, isNull);
    expect(controller.fillFraction, 0);
    expect(controller.percentOfGoal, isNull);
    expect(controller.usualFraction, isNull);
    expect(controller.chip, StepsChip.ahead);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(StepsFixture.failed());

    expect(controller.pageState, StepsPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = StepsFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, StepsPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(StepsFixture.offline());

    expect(controller.pageState, StepsPageState.offline);
    expect(controller.savedCopyClock, '09:40');
  });

  test('a 12 h choice draws the saved copy time with am and pm', () async {
    await chooseDisplayPrefs(timeFormat: '12h');
    final controller = await _load(StepsFixture.offline());

    expect(controller.savedCopyClock, '9:40 am');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(StepsFixture.notesFail());

    expect(controller.pageState, StepsPageState.hourlyBars);
    expect(controller.note, isNull);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(StepsFixture.hourlyBars());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.dayLabel, 'SUN 29 NOV');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = StepsFixture.hourlyBars();
    final old = Completer<StepsDay>();
    final fresh = Completer<StepsDay>();
    when(
      () => fixture.stepsService.fetchDay('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.stepsService.fetchDay('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.metrics.fetchDay(any())).thenAnswer(
      (_) async => const DayMetric(dayKey: healthDayKey, steps: 7480),
    );
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: StepsController.noteSlot),
    );
    final controller = StepsController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      steps: fixture.stepsService,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const StepsDay(dayKey: '2026-11-29', goal: 10000));
    await newLoad;
    old.complete(const StepsDay(dayKey: '2026-11-30', goal: 12000));
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.steps.value?.goal, 10000);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = StepsFixture.hourlyBars();
    final old = Completer<StepsDay>();
    final fresh = Completer<StepsDay>();
    when(
      () => fixture.stepsService.fetchDay('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.stepsService.fetchDay('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.metrics.fetchDay(any())).thenAnswer(
      (_) async => const DayMetric(dayKey: healthDayKey, steps: 7480),
    );
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: StepsController.noteSlot),
    );
    final controller = StepsController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      steps: fixture.stepsService,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(const StepsDay(dayKey: '2026-11-29', goal: 10000));
    await newLoad;
    old.completeError(
      const ApiException(type: ApiFailureType.serverError, path: '/api/steps'),
    );
    await staleLoad;

    expect(controller.steps.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });

  test('the week and month read the loaded totals and keep missing days '
      'missing', () async {
    final fixture = StepsFixture.hourlyBars();
    final controller = await _load(fixture);
    controller.steps.value = healthSparseStepsDay();

    await controller.selectPeriod(StepsPeriod.week);

    expect(controller.pageState, StepsPageState.range);
    expect(controller.rangeStart, '2026-11-24');
    expect(controller.rangeBars, [null, 6000, null, 9000, null, null, 3000]);
    expect(controller.rangeDaysWithData, 3);
    expect(controller.rangeAverage, 6000);

    await controller.selectPeriod(StepsPeriod.month);

    final bars = controller.rangeBars;
    expect(bars, hasLength(30));
    expect(bars.whereType<double>(), [12000, 6000, 9000, 3000]);
    expect(bars[19], 12000);
    expect(bars[28], isNull);
    expect(controller.rangeDaysWithData, 4);
    expect(controller.rangeAverage, 7500);
    verifyNever(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    );
  });

  test('a range with no counted day draws the empty page', () async {
    final controller = await _load(StepsFixture.hourlyBars());
    controller.steps.value = StepsDay(
      dayKey: healthDayKey,
      totals30: [_total('2026-11-10', 5000), _total('2026-11-28', 0)],
    );

    await controller.selectPeriod(StepsPeriod.week);

    expect(controller.pageState, StepsPageState.noSteps);
    expect(controller.rangeAverage, isNull);
    expect(controller.rangeBars, everyElement(isNull));
  });

  test('6M and Y read the dated history once each, inside the cap', () async {
    final fixture = StepsFixture.hourlyBars();
    _stubHistory(fixture, const [
      DayMetric(dayKey: '2026-06-03', steps: 4000),
      DayMetric(dayKey: '2026-06-04'),
      DayMetric(dayKey: '2026-11-25', steps: 6000),
      DayMetric(dayKey: '2026-11-29', steps: 8000),
    ]);
    final controller = await _load(fixture);

    await controller.selectPeriod(StepsPeriod.sixMonths);

    verify(
      () => fixture.metrics.fetchRange(from: '2026-06-02', to: '2026-11-30'),
    ).called(1);
    final bars = controller.rangeBars;
    expect(bars, hasLength(26));
    expect(bars.first, 4000);
    expect(bars.last, 7000);
    expect(bars.sublist(1, 25), everyElement(isNull));
    expect(controller.rangeDaysWithData, 3);
    expect(controller.rangeAverage, 6000);
    expect(controller.pageState, StepsPageState.range);

    await controller.selectPeriod(StepsPeriod.week);
    await controller.selectPeriod(StepsPeriod.sixMonths);
    verifyNever(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    );

    await controller.selectPeriod(StepsPeriod.year);

    verify(
      () => fixture.metrics.fetchRange(from: '2025-12-02', to: '2026-11-30'),
    ).called(1);
    expect(controller.rangeBars, hasLength(52));
    expect(StepsPeriod.year.days, lessThanOrEqualTo(366));
  });

  test('a failed history read can be retried and never shows data', () async {
    final fixture = StepsFixture.hourlyBars();
    var calls = 0;
    when(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      if (calls++ == 0) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        );
      }
      return const [DayMetric(dayKey: '2026-11-29', steps: 8000)];
    });
    final controller = await _load(fixture);

    await controller.selectPeriod(StepsPeriod.sixMonths);
    expect(controller.pageState, StepsPageState.failed);
    expect(controller.history, isEmpty);

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, StepsPageState.range);
    expect(controller.rangeAverage, 8000);
  });

  test('a late history reply for an earlier period never replaces the '
      'newer one', () async {
    final fixture = StepsFixture.hourlyBars();
    final six = Completer<List<DayMetric>>();
    final year = Completer<List<DayMetric>>();
    when(
      () => fixture.metrics.fetchRange(from: '2026-06-02', to: '2026-11-30'),
    ).thenAnswer((_) => six.future);
    when(
      () => fixture.metrics.fetchRange(from: '2025-12-02', to: '2026-11-30'),
    ).thenAnswer((_) => year.future);
    final controller = await _load(fixture);

    final sixRead = controller.selectPeriod(StepsPeriod.sixMonths);
    final yearRead = controller.selectPeriod(StepsPeriod.year);
    year.complete(const [DayMetric(dayKey: '2026-03-01', steps: 5000)]);
    await yearRead;
    six.complete(const [DayMetric(dayKey: '2026-11-29', steps: 9000)]);
    await sixRead;

    expect(controller.period.value, StepsPeriod.year);
    expect(controller.history.map((day) => day.dayKey), ['2026-03-01']);
    expect(controller.rangeAverage, 5000);
  });

  test('the next day stops at today and the previous day moves back', () async {
    final today = todayDayKey();
    final fixture = StepsFixture.hourlyBars();
    fixture.put();
    final controller = StepsController(
      dayKey: shiftDayKey(today, -1),
      metrics: fixture.metrics,
      steps: fixture.stepsService,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );
    await controller.load();
    expect(controller.canGoNext, isTrue);

    await controller.nextDay();
    expect(controller.dayKey.value, today);
    expect(controller.canGoNext, isFalse);
    clearInteractions(fixture.stepsService);

    await controller.nextDay();
    expect(controller.dayKey.value, today);
    verifyNever(() => fixture.stepsService.fetchDay(any()));

    await controller.previousDay();
    expect(controller.dayKey.value, shiftDayKey(today, -1));
  });

  test('the neighbours open for the day on screen', () async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    final controller = await _load(StepsFixture.hourlyBars());
    await controller.setDay('2026-11-12');

    controller.openCalories();

    verify(
      () => shell.open(NavTab.trends, metric: 'calories', dayKey: '2026-11-12'),
    ).called(1);
  });
}
