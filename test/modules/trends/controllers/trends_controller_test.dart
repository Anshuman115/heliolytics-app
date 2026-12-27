import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/year_trend.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import '../../../support/fixed_today.dart';
import '../../../support/haptics_support.dart';

const _dayKey = '2026-11-30';

class _MockTrendsService extends Mock implements TrendsService {}

class _MockNotesService extends Mock implements NotesService {}

class _MockSyncOrchestrator extends Mock implements SyncOrchestratorService {}

NotesService _stubNotes([DayNotes? dayNotes]) {
  final notes = _MockNotesService();
  when(
    () => notes.fetchDay(any()),
  ).thenAnswer((_) async => dayNotes ?? const DayNotes(dayKey: _dayKey));
  return notes;
}

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));

  group('selection feedback', () {
    TrendsController build() => TrendsController(
      _MockTrendsService(),
      notes: _stubNotes(),
      dayKeys: fixedToday(_dayKey),
    );

    test('a changed metric, period or measure is felt once each', () async {
      final felt = recordHaptics();
      final controller = build();

      await controller.selectMetric(TrendsMetric.recovery);
      await controller.selectPeriod(TrendPeriod.day);
      await controller.selectHrvMeasure(HrvMeasure.rmssd);
      expect(felt, isEmpty);

      await controller.selectMetric(TrendsMetric.hrv);
      await controller.selectMetric(TrendsMetric.hrv);
      expect(felt, hasLength(1));

      await controller.selectPeriod(TrendPeriod.month);
      await controller.selectPeriod(TrendPeriod.month);
      expect(felt, hasLength(2));

      await controller.selectHrvMeasure(HrvMeasure.sdnn);
      await controller.selectHrvMeasure(HrvMeasure.sdnn);
      expect(felt, [selectionTick, selectionTick, selectionTick]);
    });

    test('a metric that also leaves the year view is felt once', () async {
      final felt = recordHaptics();
      final controller = build()..period.value = TrendPeriod.year;

      await controller.selectMetric(TrendsMetric.temp);

      expect(controller.period.value, TrendPeriod.day);
      expect(felt, [selectionTick]);
    });

    test('a year the metric does not have is silent', () async {
      final felt = recordHaptics();
      final controller = build()..metric.value = TrendsMetric.temp;

      await controller.selectPeriod(TrendPeriod.year);

      expect(felt, isEmpty);
    });

    test('a link that moves the metric and period is silent', () async {
      final felt = recordHaptics();
      final controller = build();

      await controller.openLink(
        metricId: 'hrv',
        requestedPeriod: TrendPeriod.month,
      );

      expect(controller.metric.value, TrendsMetric.hrv);
      expect(controller.period.value, TrendPeriod.month);
      expect(felt, isEmpty);
    });
  });

  test('the hr link a nudge sends opens heart rate', () async {
    final controller = TrendsController(
      _MockTrendsService(),
      notes: _stubNotes(),
      dayKeys: fixedToday(_dayKey),
    );

    await controller.openLink(metricId: 'hr', dayKey: _dayKey);

    expect(controller.unknownMetric.value, isFalse);
    expect(controller.metric.value, TrendsMetric.heartRate);
  });

  group('TrendsController initial metric', () {
    test('a null name keeps Recovery and loads it', () {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.onInit();

      expect(controller.metric.value, TrendsMetric.recovery);
      expect(controller.unknownMetric.value, isFalse);
      expect(controller.screenState, TrendsScreenState.loading);
      verify(() => service.recoveryDay(_dayKey)).called(1);
    });

    test('a known name selects that metric and loads it', () {
      final service = _MockTrendsService();
      when(() => service.spo2Day(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 97),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'spo2',
      );
      controller.onInit();

      expect(controller.metric.value, TrendsMetric.spo2);
      expect(controller.unknownMetric.value, isFalse);
      verify(() => service.spo2Day(_dayKey)).called(1);
    });

    test('an old health page id selects its Trends metric', () {
      final service = _MockTrendsService();
      when(() => service.heartRateDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 68),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'continuous_hr',
      );
      controller.onInit();

      expect(controller.metric.value, TrendsMetric.heartRate);
      expect(controller.unknownMetric.value, isFalse);
    });

    test('maps every link id to its Trends metric', () {
      const expected = {
        'recovery': TrendsMetric.recovery,
        'readiness': TrendsMetric.recovery,
        'sleep': TrendsMetric.sleep,
        'stress': TrendsMetric.stress,
        'hrv': TrendsMetric.hrv,
        'rhr': TrendsMetric.rhr,
        'restingHr': TrendsMetric.rhr,
        'heartRate': TrendsMetric.heartRate,
        'continuous_hr': TrendsMetric.heartRate,
        'spo2': TrendsMetric.spo2,
        'breath': TrendsMetric.breath,
        'resp_rate': TrendsMetric.breath,
        'respiratoryRate': TrendsMetric.breath,
        'temp': TrendsMetric.temp,
        'temperature': TrendsMetric.temp,
        'load': TrendsMetric.load,
        'calories': TrendsMetric.calories,
        'avgHr': TrendsMetric.avgHr,
        'avg_hr': TrendsMetric.avgHr,
        'efficiency': TrendsMetric.efficiency,
        'sleep_efficiency': TrendsMetric.efficiency,
        'sleepHrs': TrendsMetric.sleepHrs,
        'sleep_hours': TrendsMetric.sleepHrs,
        'inBed': TrendsMetric.inBed,
        'time_in_bed': TrendsMetric.inBed,
      };
      for (final entry in expected.entries) {
        expect(
          TrendsMetric.fromLinkId(entry.key),
          entry.value,
          reason: entry.key,
        );
      }
      expect(TrendsMetric.fromLinkId('skin_temp_v2'), isNull);
      expect(TrendsMetric.fromLinkId(null), isNull);
    });

    test('opens on the day the link names and still loads Day', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: '2026-11-20', value: 52),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'hrv',
        initialDay: '2026-11-20',
      );
      controller.onInit();
      await controller.load();

      expect(controller.metric.value, TrendsMetric.hrv);
      expect(controller.dayKey.value, '2026-11-20');
      expect(controller.period.value, TrendPeriod.day);
      expect(controller.isToday, isFalse);
      verify(
        () => service.hrvDay('2026-11-20'),
      ).called(greaterThanOrEqualTo(1));
    });

    test('an unknown name raises the unknown state and loads nothing', () {
      final service = _MockTrendsService();

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'nonsense',
      );
      controller.onInit();

      expect(controller.unknownMetric.value, isTrue);
      expect(controller.screenState, TrendsScreenState.unknownMetric);
      verifyNever(() => service.recoveryDay(any()));
      verifyNever(() => service.spo2Day(any()));
    });

    test(
      'backToTrends clears the unknown state and loads Recovery Day',
      () async {
        final service = _MockTrendsService();
        when(
          () => service.recoveryDay(any()),
        ).thenAnswer((_) async => _recoveryDay());

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
          initialMetric: 'nonsense',
        );
        controller.onInit();
        await controller.backToTrends();

        expect(controller.unknownMetric.value, isFalse);
        expect(controller.metric.value, TrendsMetric.recovery);
        expect(controller.period.value, TrendPeriod.day);
        expect(controller.screenState, TrendsScreenState.recoveryDay);
      },
    );
  });

  group('TrendsController open link', () {
    test('a link sets the metric and the day in one read', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );
      when(
        () => service.stressDay(any()),
      ).thenAnswer((_) async => _stressDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'hrv',
      );
      controller.onInit();
      clearInteractions(service);

      await controller.openLink(metricId: 'stress', dayKey: '2026-11-20');

      expect(controller.metric.value, TrendsMetric.stress);
      expect(controller.dayKey.value, '2026-11-20');
      expect(controller.period.value, TrendPeriod.day);
      verify(() => service.stressDay('2026-11-20')).called(1);
    });

    test('a link with no metric moves only the day', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (invocation) async => MetricDaySummary(
          dayKey: invocation.positionalArguments.first as String,
          value: 52,
        ),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'hrv',
      );
      controller.onInit();
      clearInteractions(service);

      await controller.openLink(dayKey: '2026-11-20');

      expect(controller.metric.value, TrendsMetric.hrv);
      expect(controller.dayKey.value, '2026-11-20');
      verify(() => service.hrvDay('2026-11-20')).called(1);
    });

    test('an unknown id opens the unknown frame and reads nothing', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'hrv',
      );
      controller.onInit();
      clearInteractions(service);

      await controller.openLink(metricId: 'skin_temp_v2', dayKey: '2026-11-20');

      expect(controller.unknownMetric.value, isTrue);
      expect(controller.unknownLinkName.value, 'skin_temp_v2');
      expect(controller.dayKey.value, '2026-11-20');
      expect(controller.screenState, TrendsScreenState.unknownMetric);
      verifyNever(() => service.hrvDay('2026-11-20'));
    });

    test('a known link leaves the unknown frame and reads it', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'nonsense',
      );
      controller.onInit();
      expect(controller.unknownMetric.value, isTrue);

      await controller.openLink(metricId: 'hrv', dayKey: _dayKey);

      expect(controller.unknownMetric.value, isFalse);
      expect(controller.unknownLinkName.value, isNull);
      expect(controller.metric.value, TrendsMetric.hrv);
      verify(() => service.hrvDay(_dayKey)).called(1);
    });
  });

  group('TrendsController recovery', () {
    test('reports the day state with every OpenPencil value', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.load();

      expect(controller.screenState, TrendsScreenState.recoveryDay);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.isToday, isTrue);
      expect(controller.recoveryValueText, '78');
      expect(controller.recoveryBaselineText, '68');
    });

    test(
      'a missing baseline stays as served',
      () async {
        final service = _MockTrendsService();
        when(() => service.recoveryDay(any())).thenAnswer(
          (_) async =>
              _recoveryDay(baselineAverage: null, nightsScored: null),
        );

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
        );
        await controller.load();

        expect(controller.recoveryBaselineText, '—');
      },
    );

    test('reports each range state and its counts', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryTrend(
          dayKey: any(named: 'dayKey'),
          period: TrendPeriod.week,
        ),
      ).thenAnswer(
        (_) async => _recoveryTrend(
          from: '2026-11-24',
          average: 70,
          good: 4,
          fair: 2,
          low: 1,
        ),
      );
      when(
        () => service.recoveryTrend(
          dayKey: any(named: 'dayKey'),
          period: TrendPeriod.month,
        ),
      ).thenAnswer(
        (_) async => _recoveryTrend(
          from: '2026-11-01',
          average: 68,
          good: 15,
          fair: 14,
          low: 1,
        ),
      );
      when(
        () => service.recoveryTrend(
          dayKey: any(named: 'dayKey'),
          period: TrendPeriod.sixMonths,
        ),
      ).thenAnswer(
        (_) async => _recoveryTrend(
          from: '2026-06-04',
          average: 66,
          good: 96,
          fair: 72,
          low: 12,
        ),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.recoveryWeek);
      expect(controller.recoveryAverageText, '70');
      expect(controller.recoveryTodayValueText, '78');
      expect(controller.recoveryGoodText, '4');
      expect(controller.recoveryFairText, '2');
      expect(controller.recoveryLowText, '1');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.recoveryMonth);
      expect(controller.recoveryAverageText, '68');
      expect(controller.recoveryGoodText, '15');

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.recoverySixMonths);
      expect(controller.recoveryAverageText, '66');
      expect(controller.recoveryGoodText, '96');
      expect(controller.recoveryLowText, '12');
    });
  });

  group('TrendsController sleep', () {
    test('reports the day state with stages and sleep stress', () async {
      final service = _MockTrendsService();
      when(() => service.sleepDay(any())).thenAnswer((_) async => _sleepDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.sleep);

      expect(controller.screenState, TrendsScreenState.sleepDay);
      expect(controller.sleepScoreText, '86');
      expect(controller.sleepTotalText, '7h 46m');
      expect(controller.sleepStartText, '22:58');
      expect(controller.sleepEndText, '06:44');
      expect(controller.sleepLightText, '3h 51m');
      expect(controller.sleepRemText, '1h 52m');
      expect(controller.sleepDeepText, '1h 38m');
      expect(controller.sleepAwakeText, '25m');
      expect(controller.sleepInBedText, '8h 11m');
      expect(controller.sleepEfficiencyText, '95');
      expect(controller.sleepWokeText, '4');
      expect(controller.sleepNapsText, '0');
      expect(controller.sleepVsPriorText, '+4');
      expect(controller.sleepDay.value!.stages, hasLength(1));
    });

    test('a cut timeline reports the partial stages state', () async {
      final service = _MockTrendsService();
      when(
        () => service.sleepDay(any()),
      ).thenAnswer((_) async => _sleepDay(truncated: true));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.sleep);

      expect(controller.screenState, TrendsScreenState.sleepStagesPartial);
      expect(controller.sleepAwakeText, '—');
      expect(controller.sleepWokeText, '—');
      expect(controller.sleepDay.value!.stages, hasLength(1));
    });

    test('reports each range state and its averages', () async {
      final service = _MockTrendsService();
      when(() => service.sleepDay(any())).thenAnswer((_) async => _sleepDay());
      when(
        () => service.sleepTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) async => _sleepTrend());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.sleep);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.sleepWeek);
      expect(controller.sleepAverageText, '81');
      expect(controller.sleepTodayValueText, '86');
      expect(controller.sleepAverageAsleepText, '7h 51m');
      expect(controller.sleepAverageEfficiencyText, '93');
      expect(controller.sleepShortNightsText, '22');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.sleepMonth);

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.sleepSixMonths);
    });
  });

  group('TrendsController stress', () {
    test('draws a fractional day average as a whole number', () async {
      final service = _MockTrendsService();
      when(() => service.stressDay(any())).thenAnswer(
        (_) async => const StressDaySummary(
          dayKey: _dayKey,
          average: 32.4,
          hours: [],
          halfHours: [],
          wholeDay: StressZoneBreakdown.empty(),
          duringSleep: StressZoneBreakdown.empty(),
        ),
      );
      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );

      await controller.selectMetric(TrendsMetric.stress);

      expect(controller.stressValueText, '32');
    });

    test('reports the day state with both zone splits', () async {
      final service = _MockTrendsService();
      when(
        () => service.stressDay(any()),
      ).thenAnswer((_) async => _stressDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.stress);

      expect(controller.screenState, TrendsScreenState.stressDay);
      expect(controller.stressValueText, '32');
      expect(controller.stressDay.value!.hours, hasLength(24));
      expect(controller.stressWholeDayLowText, '15h 40m');
      expect(controller.stressWholeDayMediumText, '6h 30m');
      expect(controller.stressWholeDayHighText, '1h 50m');
    });

    test('reports each range state and its counts', () async {
      final service = _MockTrendsService();
      when(
        () => service.stressDay(any()),
      ).thenAnswer((_) async => _stressDay());
      when(
        () => service.stressTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) async => _stressTrend());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.stress);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.stressWeek);
      expect(controller.stressAverageText, '33.6');
      expect(controller.stressTodayValueText, '32');
      expect(controller.stressLowText, '6');
      expect(controller.stressMediumText, '1');
      expect(controller.stressHighText, '0');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.stressMonth);

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.stressSixMonths);
    });
  });

  group('TrendsController load states', () {
    test('reports loading while the request is in flight', () async {
      final service = _MockTrendsService();
      final pending = Completer<RecoveryDaySummary>();
      when(() => service.recoveryDay(any())).thenAnswer((_) => pending.future);

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      final load = controller.load();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.screenState, TrendsScreenState.loading);

      pending.complete(_recoveryDay());
      await load;

      expect(controller.status.value, LoadStatus.ready);
    });

    test('a service failure reports the failed state', () async {
      final service = _MockTrendsService();
      when(() => service.recoveryDay(any())).thenThrow(StateError('boom'));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.screenState, TrendsScreenState.failed);
    });

    test('retry loads again after a failure', () async {
      final service = _MockTrendsService();
      var calls = 0;
      when(() => service.recoveryDay(any())).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw StateError('boom');
        return _recoveryDay();
      });

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.load();
      expect(controller.screenState, TrendsScreenState.failed);

      await controller.retry();

      expect(controller.screenState, TrendsScreenState.recoveryDay);
      expect(controller.recoveryValueText, '78');
    });
  });

  group('TrendsController temp', () {
    test('reports the day state and row values', () async {
      final service = _MockTrendsService();
      when(() => service.tempDay(any())).thenAnswer((_) async => _tempDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.temp);

      expect(controller.screenState, TrendsScreenState.tempDay);
      expect(controller.tempValueText, '+0.1');
      expect(controller.tempAverageText, '32.88');
      expect(controller.tempMinText, '31.60');
      expect(controller.tempMaxText, '34.05');
      expect(controller.tempPointsText, '412');
      expect(controller.tempLastNightText, '+0.1');
      expect(controller.tempBaselineText, '0.0');
      expect(controller.tempInRangeText, '24');
    });

    for (final hasDay in [true, false]) {
      test('minutes show without a night, day row $hasDay', () async {
        final service = _MockTrendsService();
        when(() => service.tempDay(any())).thenAnswer(
          (_) async => TempDaySummary(
            minute: MetricDaySummary(
              dayKey: _dayKey,
              points: 3,
              max: 32.5,
              hasDay: hasDay,
            ),
          ),
        );

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
        );
        await controller.selectMetric(TrendsMetric.temp);

        expect(controller.screenState, TrendsScreenState.tempDay);
        expect(controller.tempValueText, '—');
        expect(controller.tempMaxText, '32.50');
      });
    }

    test('reports W, M and 6M with counts and dots', () async {
      final service = _MockTrendsService();
      when(() => service.tempDay(any())).thenAnswer((_) async => _tempDay());
      when(
        () => service.tempTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (call) async => _tempTrend(call.namedArguments[#period] as TrendPeriod),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.temp);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.tempWeek);
      expect(controller.tempRangeAverageText, '+0.2');
      expect(controller.tempRangeTodayText, '+0.2');
      expect(controller.bandCounts.good, 4);
      expect(controller.dots, hasLength(7));
      expect(controller.dots[1], TrendBand.fair);
      expect(controller.dots[5], isNull);
      expect(controller.tempDay.value, isNull);
      expect(controller.tempTrend.value, isNotNull);

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.tempMonth);
      expect(controller.tempRangeAverageText, '+0.1');
      expect(controller.bandCounts.good, 30);
      expect(controller.dots, hasLength(30));

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.tempSixMonths);
      expect(controller.tempRangeAverageText, '+0.5');
      expect(controller.bandCounts.good, 15);
      expect(controller.dots, hasLength(12));
      expect(controller.dots.first, TrendBand.good);
      expect(controller.dots[1], TrendBand.fair);
      expect(controller.dots[2], isNull);
    });
  });

  group('TrendsController load', () {
    test('reports the day state and row values', () async {
      final service = _MockTrendsService();
      when(() => service.loadDay(any())).thenAnswer((_) async => _loadDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.load);

      expect(controller.screenState, TrendsScreenState.loadDay);
      expect(controller.loadValueText, '12.4');
      expect(controller.loadDeltaText, '+2.6');
      expect(controller.loadStepsText, '11,240');
      expect(controller.loadZones1to3Text, '2h 05m');
      expect(controller.loadZones4to5Text, '0h 18m');
    });

    test('reports W, M and 6M and leaves a day with no load out', () async {
      final service = _MockTrendsService();
      when(() => service.loadDay(any())).thenAnswer((_) async => _loadDay());
      when(
        () => service.loadTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (call) async => _loadTrend(call.namedArguments[#period] as TrendPeriod),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.load);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.loadWeek);
      expect(controller.loadRangeAverageText, '10.6');
      expect(controller.loadRangeTodayText, '12.4');
      expect(controller.bandCounts.good, 2);
      expect(controller.dots, hasLength(7));
      expect(controller.dots.first, isNull);
      expect(controller.dots[1], TrendBand.good);
      expect(controller.loadTrend.value!.dailyValues.first, isNull);

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.loadMonth);
      expect(controller.bandCounts.fair, 30);
      expect(controller.dots, hasLength(30));

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.loadSixMonths);
      expect(controller.bandCounts.low, 0);
      expect(controller.dots, hasLength(12));
      expect(controller.dots.every((band) => band == null), isTrue);
    });
  });

  group('TrendsController calories', () {
    test('reports the day state and row values', () async {
      final service = _MockTrendsService();
      when(
        () => service.caloriesDay(any()),
      ).thenAnswer((_) async => _caloriesDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.calories);

      expect(controller.screenState, TrendsScreenState.caloriesDay);
      expect(controller.caloriesValueText, '540');
      expect(controller.caloriesDeltaText, '+128');
      expect(controller.caloriesSessionsText, '2');
      expect(controller.caloriesDayTotalText, '2,480');
      expect(controller.caloriesWorkoutRows, [
        (name: 'Running', value: '412'),
        (name: 'Yoga', value: '128'),
      ]);
    });

    test('reports W, M and 6M with counts and dots', () async {
      final service = _MockTrendsService();
      when(
        () => service.caloriesDay(any()),
      ).thenAnswer((_) async => _caloriesDay());
      when(
        () => service.caloriesTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (call) async =>
            _caloriesTrend(call.namedArguments[#period] as TrendPeriod),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.calories);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.caloriesWeek);
      expect(controller.caloriesRangeAverageText, '434');
      expect(controller.caloriesRangeTodayText, '540');
      expect(controller.bandCounts.good, 4);
      expect(controller.dots, hasLength(7));
      expect(controller.dots.first, TrendBand.low);

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.caloriesMonth);
      expect(controller.bandCounts.good, 30);
      expect(controller.dots, hasLength(30));

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.caloriesSixMonths);
      expect(controller.dots, hasLength(12));
      expect(controller.dots.first, TrendBand.good);
      expect(controller.dots[1], TrendBand.low);
    });
  });

  group('TrendsController avg hr', () {
    test('reports the day state, the chip and its values', () async {
      final service = _MockTrendsService();
      when(() => service.avgHrDay(any())).thenAnswer((_) async => _avgHrDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.avgHr);

      expect(controller.screenState, TrendsScreenState.avgHrDay);
      expect(controller.avgHrDay.value!.chip, AvgHrChip.normal);
      expect(controller.avgHrValueText, '68');
      expect(controller.avgHrAverageText, '68');
      expect(controller.avgHrMinText, '48');
      expect(controller.avgHrMaxText, '176');
      expect(controller.avgHrPointsText, '1,280');
      expect(controller.avgHrBandLow, 65);
      expect(controller.avgHrBandHigh, 75);
    });

    test('draws no band when the 30-day mean is missing', () async {
      final service = _MockTrendsService();
      when(() => service.avgHrDay(any())).thenAnswer(
        (_) async => const AvgHrDaySummary(
          metric: MetricDaySummary(dayKey: _dayKey, value: 68),
        ),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.avgHr);

      expect(controller.avgHrBandLow, isNull);
      expect(controller.avgHrBandHigh, isNull);
    });

    test(
      'every range other than Day is disabled and keeps the day value',
      () async {
        final service = _MockTrendsService();
        when(
          () => service.avgHrDay(any()),
        ).thenAnswer((_) async => _avgHrDay());

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
        );
        await controller.selectMetric(TrendsMetric.avgHr);

        for (final period in [
          TrendPeriod.week,
          TrendPeriod.month,
          TrendPeriod.sixMonths,
        ]) {
          await controller.selectPeriod(period);
          expect(controller.screenState, TrendsScreenState.avgHrDisabled);
        }

        verify(() => service.avgHrDay(_dayKey)).called(4);
        expect(controller.avgHrValueText, '68');
      },
    );
  });

  group('TrendsController efficiency', () {
    test('reports the day state, the chip and its rows', () async {
      final service = _MockTrendsService();
      when(
        () => service.efficiencyDay(any()),
      ).thenAnswer((_) async => _efficiencyDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.efficiency);

      expect(controller.screenState, TrendsScreenState.efficiencyDay);
      expect(controller.efficiencyDay.value!.chip, EfficiencyChip.good);
      expect(controller.efficiencyValueText, '95');
      expect(controller.efficiencyAsleepText, '7h 46m');
      expect(controller.efficiencyAwakeText, '25m');
      expect(controller.efficiencyInBedText, '8h 11m');
      expect(controller.efficiencyDeepRemText, '3h 30m');
    });

    test(
      'every range other than Day is disabled and keeps the day value',
      () async {
        final service = _MockTrendsService();
        when(
          () => service.efficiencyDay(any()),
        ).thenAnswer((_) async => _efficiencyDay());

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
        );
        await controller.selectMetric(TrendsMetric.efficiency);

        for (final period in [
          TrendPeriod.week,
          TrendPeriod.month,
          TrendPeriod.sixMonths,
        ]) {
          await controller.selectPeriod(period);
          expect(controller.screenState, TrendsScreenState.efficiencyDisabled);
        }

        verify(() => service.efficiencyDay(_dayKey)).called(4);
        expect(controller.efficiencyValueText, '95');
      },
    );
  });

  group('TrendsController sleep hrs', () {
    test('reports the day state and row values', () async {
      final service = _MockTrendsService();
      when(
        () => service.sleepHrsDay(any()),
      ).thenAnswer((_) async => _sleepHrsDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.sleepHrs);

      expect(controller.screenState, TrendsScreenState.sleepHrsDay);
      expect(controller.sleepHrsValueText, '7.8');
      expect(controller.sleepHrsDeltaText, '+0.4');
      expect(controller.sleepHrsScoreText, '86');
      expect(controller.sleepHrsLightsOutText, '22:58');
      expect(controller.sleepHrsWokeText, '06:44');
      expect(controller.sleepHrsEfficiencyText, '95');
      expect(controller.sleepHrsInBedText, '8h 11m');
    });

    test('reports W, M and 6M with counts and dots', () async {
      final service = _MockTrendsService();
      when(
        () => service.sleepHrsDay(any()),
      ).thenAnswer((_) async => _sleepHrsDay());
      when(
        () => service.sleepHrsTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (call) async =>
            _sleepHrsTrend(call.namedArguments[#period] as TrendPeriod),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.sleepHrs);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.sleepHrsWeek);
      expect(controller.sleepHrsRangeAverageText, '7.4');
      expect(controller.sleepHrsRangeTodayText, '7.8');
      expect(controller.bandCounts.good, 2);
      expect(controller.dots, hasLength(7));
      expect(controller.dots[5], isNull);

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.sleepHrsMonth);
      expect(controller.bandCounts.good, 30);
      expect(controller.dots, hasLength(30));

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.sleepHrsSixMonths);
      expect(controller.bandCounts.good, 15);
      expect(controller.bandCounts.fair, 165);
      expect(controller.dots, hasLength(12));
      expect(controller.dots.first, TrendBand.good);
      expect(controller.dots.last, TrendBand.fair);
    });
  });

  group('TrendsController in bed', () {
    test('reports the day state and row values', () async {
      final service = _MockTrendsService();
      when(() => service.inBedDay(any())).thenAnswer((_) async => _inBedDay());

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.inBed);

      expect(controller.screenState, TrendsScreenState.inBedDay);
      expect(controller.inBedValueText, '8.2');
      expect(controller.inBedDeltaText, '+0.1');
      expect(controller.inBedAsleepText, '7h 46m');
      expect(controller.inBedAwakeText, '25m');
      expect(controller.inBedEfficiencyText, '95');
    });

    test('reports W, M and 6M with counts and dots', () async {
      final service = _MockTrendsService();
      when(() => service.inBedDay(any())).thenAnswer((_) async => _inBedDay());
      when(
        () => service.inBedTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (call) async =>
            _inBedTrend(call.namedArguments[#period] as TrendPeriod),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectMetric(TrendsMetric.inBed);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.inBedWeek);
      expect(controller.inBedRangeAverageText, '8.1');
      expect(controller.inBedRangeTodayText, '8.2');
      expect(controller.dots, hasLength(7));

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.inBedMonth);
      expect(controller.dots, hasLength(30));

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.inBedSixMonths);
      expect(controller.dots, hasLength(12));
    });
  });

  group('TrendsController notes', () {
    test('fetches the day notes beside the metric data', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      final notes = _MockNotesService();
      when(() => notes.fetchDay(_dayKey)).thenAnswer(
        (_) async => const DayNotes(
          dayKey: _dayKey,
          notes: {'trends.trends-temp.m': 'steady all month'},
        ),
      );

      final controller = TrendsController(
        service,
        notes: notes,
        dayKeys: fixedToday(_dayKey),
      );
      await controller.load();

      expect(controller.dayNotes.value?.dayKey, _dayKey);
      verify(() => notes.fetchDay(_dayKey)).called(1);
    });

    test('reads the slot for the selected period and row', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      final notes = _MockNotesService();
      when(() => notes.fetchDay(_dayKey)).thenAnswer(
        (_) async => const DayNotes(
          dayKey: _dayKey,
          notes: {
            'trends.trends-temp.day': 'in range today',
            'trends.trends-temp.w': 'steady this week',
            'trends.trends-temp.m': 'steady all month',
            'trends.trends-temp.6m': 'steady for months',
          },
        ),
      );

      final controller = TrendsController(
        service,
        notes: notes,
        dayKeys: fixedToday(_dayKey),
      );
      await controller.load();

      expect(controller.noteFor('trends-temp'), 'in range today');
      controller.period.value = TrendPeriod.week;
      expect(controller.noteFor('trends-temp'), 'steady this week');
      controller.period.value = TrendPeriod.month;
      expect(controller.noteFor('trends-temp'), 'steady all month');
      controller.period.value = TrendPeriod.sixMonths;
      expect(controller.noteFor('trends-temp'), 'steady for months');
      expect(controller.noteFor('trends-load'), isNull);
    });

    test(
      'a failed notes fetch leaves the note null and the page loads',
      () async {
        final service = _MockTrendsService();
        when(
          () => service.recoveryDay(any()),
        ).thenAnswer((_) async => _recoveryDay());
        final notes = _MockNotesService();
        when(() => notes.fetchDay(_dayKey)).thenAnswer(
          (_) async => throw const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/notes',
          ),
        );

        final controller = TrendsController(
          service,
          notes: notes,
          dayKeys: fixedToday(_dayKey),
        );
        await controller.load();

        expect(controller.status.value, LoadStatus.ready);
        expect(controller.screenState, TrendsScreenState.recoveryDay);
        expect(controller.dayNotes.value, isNull);
        expect(controller.noteFor('trends-temp'), isNull);
      },
    );
  });

  group('TrendsController year range', () {
    test('selecting Y loads the year summary and its own status', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      _stubYear(service);

      final controller = TrendsController(
        service,
        notes: _stubNotes(
          const DayNotes(
            dayKey: _dayKey,
            notes: {'trends.trends-recovery.y': 'a steady year'},
          ),
        ),
        dayKeys: fixedToday(_dayKey),
      );
      await controller.selectPeriod(TrendPeriod.year);

      expect(controller.yearStatus.value, LoadStatus.ready);
      expect(controller.yearTrend?.weeksWithData, 52);
      expect(controller.screenState, TrendsScreenState.year);
      expect(controller.yearAverageText, '66');
      expect(controller.yearTodayValueText, '78');
      expect(controller.yearGoodText, '28');
      expect(controller.yearFairText, '19');
      expect(controller.yearLowText, '5');
      expect(controller.yearMinText, '66');
      expect(controller.yearMaxText, '66');
      expect(controller.noteFor('trends-recovery'), 'a steady year');
    });

    test('a year with gaps under 40 weeks draws the sparse frame', () async {
      final service = _MockTrendsService();
      _stubYear(service, summary: _yearSummary(weeksWithData: 19));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();

      expect(controller.yearSparse, isTrue);
      expect(controller.screenState, TrendsScreenState.sparseYear);
      expect(controller.yearAverageText, '66');
    });

    test('40 weeks with data is not sparse', () async {
      final service = _MockTrendsService();
      _stubYear(service, summary: _yearSummary(weeksWithData: 40));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();

      expect(controller.yearSparse, isFalse);
      expect(controller.screenState, TrendsScreenState.year);
    });

    test('a year request in flight draws the loading frame', () async {
      final service = _MockTrendsService();
      final pending = Completer<YearTrendSummary>();
      _stubYear(service, pending: pending);

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      final loading = controller.load();

      expect(controller.yearStatus.value, LoadStatus.loading);
      expect(controller.screenState, TrendsScreenState.yearLoading);

      pending.complete(_yearSummary());
      await loading;

      expect(controller.screenState, TrendsScreenState.year);
    });

    test('a failed year request draws the failed frame', () async {
      final service = _MockTrendsService();
      _stubYear(service, error: StateError('down'));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();

      expect(controller.yearStatus.value, LoadStatus.failed);
      expect(controller.screenState, TrendsScreenState.yearFailed);
      expect(controller.yearTrend, isNull);
    });

    test(
      'a saved copy marks the year frame offline and keeps its time',
      () async {
        final service = _MockTrendsService();
        _stubYear(service);
        final connectivity = ConnectivityState()
          // 09:02 IST, whatever the test machine zone is.
          ..markSavedCopy(DateTime.utc(2026, 11, 30, 3, 32));

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          connectivity: connectivity,
          dayKeys: fixedToday(_dayKey),
        );
        controller.period.value = TrendPeriod.year;
        await controller.load();

        expect(controller.savedCopyTime, '09:02');
        expect(controller.screenState, TrendsScreenState.yearOffline);
      },
    );

    test('loading wins over offline while the year is in flight', () async {
      final service = _MockTrendsService();
      final pending = Completer<YearTrendSummary>();
      _stubYear(service, pending: pending);
      final connectivity = ConnectivityState()
        // 09:02 IST, whatever the test machine zone is.
        ..markSavedCopy(DateTime.utc(2026, 11, 30, 3, 32));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        connectivity: connectivity,
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      final loading = controller.load();

      expect(controller.screenState, TrendsScreenState.yearLoading);

      pending.complete(_yearSummary());
      await loading;

      expect(controller.screenState, TrendsScreenState.yearOffline);
    });

    test('Y on HRV loads the year route for hrv and shows its weeks', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );
      _stubYear(service, summary: _yearSummary(average: 48));

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        initialMetric: 'hrv',
      );
      controller.onInit();
      await controller.selectPeriod(TrendPeriod.year);

      expect(controller.period.value, TrendPeriod.year);
      verify(() => service.metricYear('hrv', now: any(named: 'now'))).called(1);
      verifyNever(
        () => service.metricYear('readiness', now: any(named: 'now')),
      );
      expect(controller.screenState, TrendsScreenState.year);
      expect(controller.yearTrend?.weeksWithData, 52);
      expect(controller.yearAverageText, '48');
      expect(controller.yearHasCounts, isFalse);
      expect(controller.yearDomain.min, 0);
      expect(controller.yearDomain.max, 48);
    });

    test('each served metric asks the year route for its own id', () async {
      final ids = {
        TrendsMetric.recovery: 'readiness',
        TrendsMetric.sleep: 'sleepScore',
        TrendsMetric.stress: 'stressAvg',
        TrendsMetric.hrv: 'hrv',
        TrendsMetric.rhr: 'restingHr',
      };
      for (final entry in ids.entries) {
        expect(entry.key.yearMetricId, entry.value);
      }
      expect(
        TrendsMetric.values.where((metric) => metric.hasYear),
        unorderedEquals(ids.keys),
      );
    });

    test(
      'Y on SpO2 does nothing because the server has no year trend',
      () async {
        final service = _MockTrendsService();
        when(() => service.spo2Day(any())).thenAnswer(
          (_) async => const MetricDaySummary(dayKey: _dayKey, value: 97),
        );

        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(_dayKey),
          initialMetric: 'spo2',
        );
        controller.onInit();
        await controller.selectPeriod(TrendPeriod.year);

        expect(controller.metric.value.hasYear, isFalse);
        expect(controller.period.value, TrendPeriod.day);
        verifyNever(() => service.metricYear(any(), now: any(named: 'now')));
      },
    );

    test('Y stays selected across metrics that have a year trend', () async {
      final service = _MockTrendsService();
      _stubYear(service);

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();
      await controller.selectMetric(TrendsMetric.sleep);

      expect(controller.period.value, TrendPeriod.year);
      expect(controller.screenState, TrendsScreenState.year);
      verify(
        () => service.metricYear('sleepScore', now: any(named: 'now')),
      ).called(1);
    });

    test('switching to a metric with no year trend returns to Day', () async {
      final service = _MockTrendsService();
      _stubYear(service);
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      when(() => service.spo2Day(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 97),
      );

      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();

      await controller.selectMetric(TrendsMetric.spo2);

      expect(controller.period.value, TrendPeriod.day);
    });
  });

  group('TrendsController day rollover', () {
    late _MockTrendsService service;
    late DateTime clock;
    late TodayDayKeyService dayKeys;

    TrendsController build({String? initialDay}) {
      service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      clock = dayKeyToDate(_dayKey);
      dayKeys = TodayDayKeyService(now: () => clock);
      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: dayKeys,
        initialDay: initialDay,
      )..onInit();
      addTearDown(controller.onClose);
      return controller;
    }

    test('a tab on today moves to the new day and reloads', () async {
      final controller = build();
      await pumpEventQueue();
      clearInteractions(service);

      clock = dayKeyToDate('2026-12-01');
      dayKeys.refresh();
      await pumpEventQueue();

      expect(controller.dayKey.value, '2026-12-01');
      expect(controller.isToday, isTrue);
      verify(() => service.recoveryDay('2026-12-01')).called(1);
    });

    test('a tab on a past day stays on it', () async {
      final controller = build(initialDay: '2026-11-20');
      await pumpEventQueue();
      clearInteractions(service);

      clock = dayKeyToDate('2026-12-01');
      dayKeys.refresh();
      await pumpEventQueue();

      expect(controller.dayKey.value, '2026-11-20');
      expect(controller.isToday, isFalse);
      verifyNever(() => service.recoveryDay(any()));
    });
  });

  group('after a sync', () {
    late _MockTrendsService service;
    late Rx<SyncRunSnapshot> run;
    late TrendsController controller;

    setUp(() {
      service = _MockTrendsService();
      run = Rx<SyncRunSnapshot>(const SyncRunSnapshot());
      final sync = _MockSyncOrchestrator();
      when(() => sync.run).thenReturn(run);
      controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(_dayKey),
        sync: sync,
      );
    });

    tearDown(() => controller.onClose());

    test('an accepted upload reads today again', () async {
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => const RecoveryDaySummary(dayKey: _dayKey));
      controller.onInit();
      await pumpEventQueue();
      expect(controller.recoveryDay.value?.readiness, isNull);

      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());
      run.value = const SyncRunSnapshot(outcome: SyncAccepted());
      await pumpEventQueue();

      expect(controller.recoveryDay.value?.readiness, 78);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.recoveryValueText, '78');
    });

    test(
      'a failed read after the upload shows the error, not a skeleton',
      () async {
        when(
          () => service.recoveryDay(any()),
        ).thenAnswer((_) async => _recoveryDay());
        controller.onInit();
        await pumpEventQueue();

        when(() => service.recoveryDay(any())).thenAnswer(
          (_) async => throw const ApiException(
            type: ApiFailureType.malformedResponse,
            path: '/api/daily-metrics',
          ),
        );
        run.value = const SyncRunSnapshot(outcome: SyncAccepted());
        await pumpEventQueue();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.screenState, TrendsScreenState.failed);
      },
    );

    test(
      'a run with nothing new, a failed run and a live run read nothing',
      () async {
        when(
          () => service.recoveryDay(any()),
        ).thenAnswer((_) async => _recoveryDay());
        controller.onInit();
        await pumpEventQueue();

        run.value = const SyncRunSnapshot(outcome: SyncNothingNew());
        run.value = const SyncRunSnapshot(outcome: SyncFailed('no upload'));
        run.value = SyncRunSnapshot(
          phase: SyncPhase.uploading,
          progressPct: 90,
          startedAt: DateTime.utc(2026, 11, 30),
        );
        await pumpEventQueue();

        verify(() => service.recoveryDay(_dayKey)).called(1);
      },
    );
  });

  group('TrendsController year paging', () {
    // A Wednesday, so the latest year ends in a partial week.
    const latestEnd = '2026-12-02';
    late _MockTrendsService service;

    void stubPage(String to, {Object? error, Completer<YearTrendSummary>? at}) {
      when(
        () => service.metricYear(
          'readiness',
          now: any(named: 'now'),
          to: to,
        ),
      ).thenAnswer((_) async {
        if (error != null) throw error;
        if (at != null) return at.future;
        return _yearEnding(to);
      });
    }

    Future<TrendsController> openYear() async {
      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(latestEnd),
      );
      controller.period.value = TrendPeriod.year;
      await controller.load();
      return controller;
    }

    setUp(() {
      service = _MockTrendsService();
      when(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).thenAnswer((_) async => _yearEnding(latestEnd, today: 78));
    });

    test('the first request has no end and the latest year cannot page '
        'forward', () async {
      final controller = await openYear();

      expect(controller.yearTo.value, isNull);
      expect(controller.yearIsLatest, isTrue);
      expect(controller.yearTodayValueText, '78');
      expect(controller.yearCanPrevious, isTrue);
      expect(controller.yearCanNext, isFalse);
      await controller.showNextYear();

      verify(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).called(1);
      verifyNoMoreInteractions(service);
    });

    test('back and forward share no week and return to the latest year '
        'without an end', () async {
      stubPage('2025-12-07');
      stubPage('2024-12-08');
      final controller = await openYear();
      final latestFrom = controller.yearTrend!.fromDayKey;

      await controller.showPreviousYear();
      expect(controller.yearTo.value, shiftDayKey(latestFrom, -1));
      expect(controller.yearTo.value, '2025-12-07');
      expect(controller.yearIsLatest, isFalse);
      expect(controller.yearCanNext, isTrue);
      expect(controller.screenState, TrendsScreenState.year);
      final lastOfPast = controller.yearTrend!.points.last.weekStart;
      expect(
        dayKeyToDate(lastOfPast).isBefore(dayKeyToDate(latestFrom)),
        isTrue,
        reason: 'the past year ends before the latest year starts',
      );

      await controller.showPreviousYear();
      expect(controller.yearTo.value, '2024-12-08');

      await controller.showNextYear();
      expect(controller.yearTo.value, '2025-12-07');
      expect(controller.yearTrend!.toDayKey, '2025-12-07');

      await controller.showNextYear();
      expect(controller.yearTo.value, isNull);
      expect(controller.yearIsLatest, isTrue);
      expect(controller.yearTrend!.toDayKey, latestEnd);
      expect(controller.yearTodayValueText, '78');
      expect(controller.yearCanNext, isFalse);

      verify(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).called(2);
      // 2025-12-07 plus a year of weeks is past today, so it is capped to the
      // latest year instead of asking for a future end.
      verifyNever(
        () => service.metricYear(
          'readiness',
          now: any(named: 'now'),
          to: '2026-12-06',
        ),
      );
    });

    test('a server that does not know the end fails the page and retry '
        'asks for the same end', () async {
      stubPage(
        '2025-12-07',
        error: const ApiException(
          type: ApiFailureType.malformedResponse,
          path: '/api/metrics/readiness/trend',
        ),
      );
      final controller = await openYear();

      await controller.showPreviousYear();

      expect(controller.yearStatus.value, LoadStatus.failed);
      expect(controller.screenState, TrendsScreenState.yearFailed);
      expect(controller.yearTrend, isNull);
      expect(controller.yearTo.value, '2025-12-07');
      expect(controller.yearCanPrevious, isFalse);

      await controller.retry();

      verify(
        () => service.metricYear(
          'readiness',
          now: any(named: 'now'),
          to: '2025-12-07',
        ),
      ).called(2);
    });

    test(
      'a reply for an older page is dropped after the metric changes',
      () async {
        final pending = Completer<YearTrendSummary>();
        stubPage('2025-12-07', at: pending);
        when(
          () => service.metricYear('sleepScore', now: any(named: 'now')),
        ).thenAnswer(
          (_) async => _yearEnding(latestEnd, metricId: 'sleepScore'),
        );
        final controller = await openYear();

        final paging = controller.showPreviousYear();
        await controller.selectMetric(TrendsMetric.sleep);
        pending.complete(_yearEnding('2025-12-07'));
        await paging;

        expect(controller.yearTo.value, isNull);
        expect(controller.yearTrend?.metricId, 'sleepScore');
        expect(controller.yearTrend?.toDayKey, latestEnd);
        expect(controller.yearStatus.value, LoadStatus.ready);
      },
    );

    test('a new day or metric starts from the selected year end', () async {
      stubPage('2025-12-07');
      stubPage('2026-12-01');
      when(
        () => service.metricYear(
          'sleepScore',
          now: any(named: 'now'),
          to: '2026-12-01',
        ),
      ).thenAnswer(
        (_) async => _yearEnding('2026-12-01', metricId: 'sleepScore'),
      );
      final controller = await openYear();

      await controller.showPreviousYear();
      await controller.selectDay('2026-12-01');
      expect(controller.yearTo.value, isNull);
      expect(controller.yearTrend?.toDayKey, '2026-12-01');
      expect(controller.yearIsLatest, isFalse);
      expect(controller.yearCanNext, isFalse);

      await controller.showPreviousYear();
      expect(controller.yearTo.value, isNotNull);
      await controller.selectMetric(TrendsMetric.sleep);
      expect(controller.yearTo.value, isNull);
    });

    test(
      'a historical HRV link loads the chosen year without a Day read',
      () async {
        const end = '2026-11-24';
        when(
          () => service.metricYear(
            'hrv',
            now: any(named: 'now'),
            to: end,
          ),
        ).thenAnswer((_) async => _yearEnding(end, metricId: 'hrv'));
        final controller = TrendsController(
          service,
          notes: _stubNotes(),
          dayKeys: fixedToday(latestEnd),
        );
        await controller.openLink(
          metricId: 'hrv',
          dayKey: end,
          requestedPeriod: TrendPeriod.year,
        );
        expect(controller.yearTrend?.toDayKey, end);
        verify(
          () => service.metricYear(
            'hrv',
            now: any(named: 'now'),
            to: end,
          ),
        ).called(1);
        verifyNoMoreInteractions(service);
      },
    );

    test('only the HRV Day frame has an info sheet', () {
      final controller = TrendsController(
        service,
        notes: _stubNotes(),
        dayKeys: fixedToday(latestEnd),
      );

      expect(controller.hasInfoSheet, isFalse);
      controller.metric.value = TrendsMetric.hrv;
      expect(controller.hasInfoSheet, isTrue);
      controller.period.value = TrendPeriod.week;
      expect(controller.hasInfoSheet, isFalse);
      controller.metric.value = TrendsMetric.sleep;
      controller.period.value = TrendPeriod.day;
      expect(controller.hasInfoSheet, isFalse);
    });
  });
}

/// A year of 52 whole weeks, the last one partial, ending on [to] the way the
/// server serves it: `from` is the first week's Monday.
YearTrendSummary _yearEnding(
  String to, {
  int? today,
  String metricId = 'readiness',
}) {
  final lastWeek = weekStartKey(to, startWeekday: DateTime.monday);
  final first = shiftDayKey(lastWeek, -51 * 7);
  return YearTrendSummary(
    today: today,
    trend: YearTrend(
      metricId: metricId,
      range: 'year',
      fromDayKey: first,
      toDayKey: to,
      counts: const YearTrendCounts(good: 28, fair: 19, low: 5),
      points: [
        for (var index = 0; index < 52; index++)
          YearTrendPoint(
            weekStart: shiftDayKey(first, index * 7),
            avg: 60,
            daysWithData: 7,
          ),
      ],
    ),
  );
}

void _stubYear(
  _MockTrendsService service, {
  YearTrendSummary? summary,
  Object? error,
  Completer<YearTrendSummary>? pending,
}) {
  when(() => service.metricYear(any(), now: any(named: 'now'))).thenAnswer((
    _,
  ) async {
    if (error != null) throw error;
    if (pending != null) return pending.future;
    return summary ?? _yearSummary();
  });
}

YearTrendSummary _yearSummary({int weeksWithData = 52, double average = 66}) =>
    YearTrendSummary(
      today: 78,
      trend: YearTrend(
        metricId: 'hrv',
        range: 'year',
        fromDayKey: '2025-12-01',
        toDayKey: '2026-11-30',
        counts: const YearTrendCounts(good: 28, fair: 19, low: 5),
        points: [
          for (var index = 0; index < 52; index++)
            YearTrendPoint(
              weekStart: shiftDayKey('2025-12-01', index * 7),
              avg: index < weeksWithData ? average : null,
              daysWithData: index < weeksWithData ? 7 : 0,
            ),
        ],
      ),
    );

RecoveryDaySummary _recoveryDay({
  double? baselineAverage = 68,
  int? nightsScored = 12,
}) => RecoveryDaySummary(
  dayKey: _dayKey,
  readiness: 78,
  verdict: Verdict.push,
  status: ReadinessStatus.scored,
  baselineAverage: baselineAverage,
  nightsScored: nightsScored,
);

RecoveryTrendSummary _recoveryTrend({
  required String from,
  required double average,
  required int good,
  required int fair,
  required int low,
}) => RecoveryTrendSummary(
  fromDayKey: from,
  toDayKey: _dayKey,
  today: 78,
  average: average,
  goodDays: good,
  fairDays: fair,
  lowDays: low,
);

SleepDaySummary _sleepDay({bool truncated = false}) => SleepDaySummary(
  dayKey: _dayKey,
  score: 86,
  totalMins: 466,
  efficiencyPct: 95,
  inBedMins: 491,
  awakeMins: truncated ? null : 25,
  wakeEvents: truncated ? null : 4,
  deepMins: 98,
  remMins: 112,
  lightMins: 231,
  startedAt: DateTime.utc(2026, 11, 29, 17, 28),
  endedAt: DateTime.utc(2026, 11, 30, 1, 14),
  stagesTruncated: truncated,
  stages: [
    SleepStagePoint(
      start: DateTime.utc(2026, 11, 29, 17, 28),
      end: DateTime.utc(2026, 11, 29, 18, 8),
      type: 4,
    ),
  ],
  sleepStress: _breakdown(low: 23, high: 2, average: 18),
  vsPrior30AsleepMins: 4,
);

SleepTrendSummary _sleepTrend() => const SleepTrendSummary(
  fromDayKey: '2026-11-24',
  toDayKey: _dayKey,
  today: 86,
  averageScore: 81,
  averageAsleepMins: 471,
  averageEfficiencyPct: 93,
  shortNights: 22,
);

StressDaySummary _stressDay() => StressDaySummary(
  dayKey: _dayKey,
  average: 32,
  latestAt: DateTime.utc(2026, 11, 30, 9, 2),
  latestValue: 32,
  hours: [
    for (var hour = 0; hour < 24; hour++)
      StressHourPoint(hour: hour, value: hour == 14 ? 32 : null),
  ],
  wholeDay: _breakdown(low: 940, medium: 390, high: 110),
  duringSleep: _breakdown(low: 70, medium: 25, high: 5, average: 12),
);

StressTrendSummary _stressTrend() => const StressTrendSummary(
  fromDayKey: '2026-11-24',
  toDayKey: _dayKey,
  today: 32,
  average: 33.6,
  lowDays: 6,
  mediumDays: 1,
  highDays: 0,
);

StressZoneBreakdown _breakdown({
  int low = 0,
  int medium = 0,
  int high = 0,
  double? average,
}) {
  final minutes = {
    StressZone.low: low,
    StressZone.medium: medium,
    StressZone.high: high,
  };
  final total = low + medium + high;
  return StressZoneBreakdown(
    minutes: minutes,
    percent: {
      for (final zone in StressZone.values)
        zone: total == 0 ? 0 : (minutes[zone]! * 100 / total).round(),
    },
    average: average,
  );
}

TempDaySummary _tempDay() => const TempDaySummary(
  minute: MetricDaySummary(
    dayKey: _dayKey,
    value: 0.1,
    average: 32.884,
    min: 31.6,
    max: 34.05,
    points: 412,
    baseline: 0.0,
  ),
  nightsInRange: 24,
);

MetricTrendSummary _tempTrend(TrendPeriod period) => switch (period) {
  TrendPeriod.week => const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: _dayKey,
    today: 0.2,
    average: 0.2,
    dailyValues: [0.1, 0.6, -0.6, 0.1, 0.1, null, 0.2],
  ),
  TrendPeriod.month => MetricTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: _dayKey,
    today: 0.1,
    average: 0.1,
    dailyValues: List<double?>.filled(30, 0.1, growable: false),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => MetricTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: _dayKey,
    average: 0.5,
    dailyValues: [
      for (var index = 0; index < 180; index++)
        if (index < 15) 0.1 else if (index < 30) 0.9 else null,
    ],
  ),
  TrendPeriod.day => throw StateError('Day has no trend'),
};

LoadDaySummary _loadDay() => const LoadDaySummary(
  metric: MetricDaySummary(
    dayKey: _dayKey,
    value: 12.4,
    baseline: 9.8,
    delta: 2.6,
  ),
  steps: 11240,
  zones1to3Sec: 7500,
  zones4to5Sec: 1080,
);

MetricTrendSummary _loadTrend(TrendPeriod period) => switch (period) {
  TrendPeriod.week => const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: _dayKey,
    today: 12.4,
    average: 10.6,
    dailyValues: [null, 14, 7, 6.9, 0, null, 20],
  ),
  TrendPeriod.month => MetricTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: _dayKey,
    today: 12.4,
    average: 10,
    dailyValues: List<double?>.filled(30, 10, growable: false),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => MetricTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: _dayKey,
    average: 0,
    dailyValues: List<double?>.filled(180, null, growable: false),
  ),
  TrendPeriod.day => throw StateError('Day has no trend'),
};

CaloriesDaySummary _caloriesDay() => const CaloriesDaySummary(
  metric: MetricDaySummary(
    dayKey: _dayKey,
    value: 540,
    baseline: 412,
    delta: 128,
  ),
  workoutCount: 2,
  dayTotalKcal: 2480,
  workouts: [
    WorkoutCalories(sportName: 'Running', kcal: 412),
    WorkoutCalories(sportName: 'Yoga', kcal: 128),
  ],
);

MetricTrendSummary _caloriesTrend(TrendPeriod period) => switch (period) {
  TrendPeriod.week => const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: _dayKey,
    today: 540,
    average: 434.2857,
    dailyValues: [0, 300, 400, 500, 600, 700, 540],
  ),
  TrendPeriod.month => MetricTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: _dayKey,
    today: 540,
    average: 540,
    dailyValues: List<double?>.filled(30, 540, growable: false),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => MetricTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: _dayKey,
    average: 240,
    dailyValues: [
      for (var index = 0; index < 180; index++) index < 15 ? 600 : 200,
    ],
  ),
  TrendPeriod.day => throw StateError('Day has no trend'),
};

AvgHrDaySummary _avgHrDay() => const AvgHrDaySummary(
  metric: MetricDaySummary(
    dayKey: _dayKey,
    value: 68,
    average: 68,
    min: 48,
    max: 176,
    points: 1280,
  ),
  chip: AvgHrChip.normal,
  mean: 70,
);

SleepMetricDaySummary _efficiencyDay() => const SleepMetricDaySummary(
  metric: MetricDaySummary(dayKey: _dayKey, value: 95),
  night: SleepNightRows(
    score: 86,
    asleepMins: 466,
    awakeMins: 25,
    inBedMins: 491,
    deepPlusRemMins: 210,
    efficiencyPct: 95,
  ),
  chip: EfficiencyChip.good,
);

SleepMetricDaySummary _sleepHrsDay() => SleepMetricDaySummary(
  metric: const MetricDaySummary(
    dayKey: _dayKey,
    value: 466,
    baseline: 440.87,
    delta: 24,
  ),
  night: SleepNightRows(
    score: 86,
    asleepMins: 466,
    awakeMins: 25,
    inBedMins: 491,
    deepPlusRemMins: 210,
    efficiencyPct: 95,
    lightsOutAt: DateTime.utc(2026, 11, 29, 17, 28),
    wokeAt: DateTime.utc(2026, 11, 30, 1, 14),
  ),
);

MetricTrendSummary _sleepHrsTrend(TrendPeriod period) => switch (period) {
  TrendPeriod.week => const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: _dayKey,
    today: 466,
    average: 444,
    dailyValues: [420, 480, 400, 500, 460, null, 466],
  ),
  TrendPeriod.month => MetricTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: _dayKey,
    today: 466,
    average: 480,
    dailyValues: List<double?>.filled(30, 480, growable: false),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => MetricTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: _dayKey,
    average: 430,
    dailyValues: [
      for (var index = 0; index < 180; index++) index < 15 ? 480 : 420,
    ],
  ),
  TrendPeriod.day => throw StateError('Day has no trend'),
};

SleepMetricDaySummary _inBedDay() => const SleepMetricDaySummary(
  metric: MetricDaySummary(
    dayKey: _dayKey,
    value: 491,
    baseline: 485,
    delta: 6,
  ),
  night: SleepNightRows(
    score: 86,
    asleepMins: 466,
    awakeMins: 25,
    inBedMins: 491,
    deepPlusRemMins: 210,
    efficiencyPct: 95,
  ),
);

MetricTrendSummary _inBedTrend(TrendPeriod period) => switch (period) {
  TrendPeriod.week => const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: _dayKey,
    today: 491,
    average: 486,
    dailyValues: [480, 480, 480, 480, 430, null, 491],
  ),
  TrendPeriod.month => MetricTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: _dayKey,
    today: 491,
    average: 480,
    dailyValues: List<double?>.filled(30, 480, growable: false),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => MetricTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: _dayKey,
    today: 491,
    average: 480,
    dailyValues: List<double?>.filled(180, 480, growable: false),
  ),
  TrendPeriod.day => throw StateError('Day has no trend'),
};
