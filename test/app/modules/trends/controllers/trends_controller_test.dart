import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

const _dayKey = '2026-11-30';

class _MockTrendsService extends Mock implements TrendsService {}

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));

  group('TrendsController recovery', () {
    test('reports the day state with every Pen value', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => _recoveryDay());

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.load();

      expect(controller.screenState, TrendsScreenState.recoveryDay);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.dayHeading, 'TODAY · MON 30 NOV');
      expect(controller.recoveryValueText, '78');
      expect(controller.recoveryVerdictText, 'Push');
      expect(controller.recoveryBaselineText, '68 avg');
      expect(controller.recoveryTodayText, '78 today');
      expect(controller.recoveryStatusText, 'Scored over 12 nights · no flags');
      expect(controller.hrvValueText, '52 ms');
      expect(controller.hrvDeltaText, '+8');
      expect(controller.restingHrValueText, '54 bpm');
      expect(controller.restingHrDeltaText, '−3');
      expect(controller.breathValueText, '14.2 rpm');
      expect(controller.breathDeltaText, '+0.2');
      expect(controller.sleepValueText, '86%');
      expect(controller.sleepDeltaText, '+4');
      expect(controller.recoveryNote, 'you today');
    });

    test(
      'a served negative delta and a missing baseline stay as served',
      () async {
        final service = _MockTrendsService();
        when(() => service.recoveryDay(any())).thenAnswer(
          (_) async => _recoveryDay(
            hrvDelta: -6,
            baselineAverage: null,
            nightsScored: null,
          ),
        );

        final controller = TrendsController(service, today: () => _dayKey);
        await controller.load();

        expect(controller.hrvDeltaText, '−6');
        expect(controller.recoveryBaselineText, '—');
        expect(
          controller.recoveryStatusText,
          'Scored over — nights · no flags',
        );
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

      final controller = TrendsController(service, today: () => _dayKey);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.recoveryWeek);
      expect(controller.periodLabel, 'W');
      expect(controller.averageCaption, 'AVERAGE · 7 DAYS');
      expect(controller.rangeLabel, 'NOV 24 – NOV 30');
      expect(controller.recoveryAverageText, '70');
      expect(controller.recoveryTodayValueText, '78');
      expect(controller.recoveryGoodText, '4');
      expect(controller.recoveryFairText, '2');
      expect(controller.recoveryLowText, '1');
      expect(controller.recoveryNote, '3 days off normal');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.recoveryMonth);
      expect(controller.averageCaption, 'AVERAGE · 30 DAYS');
      expect(controller.rangeLabel, 'NOV 1 – NOV 30');
      expect(controller.recoveryAverageText, '68');
      expect(controller.recoveryGoodText, '15');
      expect(controller.recoveryNote, '15 good days');

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.recoverySixMonths);
      expect(controller.averageCaption, 'AVERAGE · 6 MONTHS');
      expect(controller.rangeLabel, 'JUN 4 – NOV 30');
      expect(controller.recoveryAverageText, '66');
      expect(controller.recoveryGoodText, '96');
      expect(controller.recoveryLowText, '12');
    });
  });

  group('TrendsController sleep', () {
    test('reports the day state with stages and sleep stress', () async {
      final service = _MockTrendsService();
      when(() => service.sleepDay(any())).thenAnswer((_) async => _sleepDay());

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.selectMetric(TrendsMetric.sleep);

      expect(controller.screenState, TrendsScreenState.sleepDay);
      expect(controller.sleepScoreText, '86');
      expect(controller.sleepTotalText, '7h 46m');
      expect(controller.sleepDurationCaption, '95% efficient');
      expect(controller.sleepNote, 'woke 4 times');
      expect(controller.sleepStartText, '22:58');
      expect(controller.sleepEndText, '06:44');
      expect(controller.sleepLightText, '3h 51m');
      expect(controller.sleepRemText, '1h 52m');
      expect(controller.sleepDeepText, '1h 38m');
      expect(controller.sleepAwakeText, '25m');
      expect(controller.sleepInBedText, '8h 11m');
      expect(controller.sleepEfficiencyText, '95%');
      expect(controller.sleepWokeText, '4 times');
      expect(controller.sleepNapsText, '0');
      expect(controller.sleepStressText, '8% · low');
      expect(controller.sleepVsPriorText, '+4m asleep');
      expect(controller.sleepStages, hasLength(1));
      expect(controller.sleepStagesNote, '');
      expect(controller.sleepStageTotalsNote, '');
    });

    test('a cut timeline reports the partial stages state', () async {
      final service = _MockTrendsService();
      when(
        () => service.sleepDay(any()),
      ).thenAnswer((_) async => _sleepDay(truncated: true));

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.selectMetric(TrendsMetric.sleep);

      expect(controller.screenState, TrendsScreenState.sleepStagesPartial);
      expect(controller.sleepDurationCaption, 'partial stages');
      expect(controller.sleepNote, 'timeline cut short');
      expect(controller.sleepAwakeText, '—');
      expect(controller.sleepWokeText, '—');
      expect(controller.sleepStagesNote, 'Strap sent part of the timeline.');
      expect(controller.sleepStageTotalsNote, 'Stage totals may be low.');
      expect(controller.sleepStages, hasLength(1));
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

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.selectMetric(TrendsMetric.sleep);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.sleepWeek);
      expect(controller.sleepAverageText, '81');
      expect(controller.sleepTodayValueText, '86');
      expect(controller.sleepAverageAsleepText, '7h 51m');
      expect(controller.sleepAverageEfficiencyText, '93%');
      expect(controller.sleepShortNightsText, '22');
      expect(controller.rangeLabel, 'NOV 24 – NOV 30');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.sleepMonth);

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.sleepSixMonths);
    });
  });

  group('TrendsController stress', () {
    test('reports the day state with both zone splits', () async {
      final service = _MockTrendsService();
      when(
        () => service.stressDay(any()),
      ).thenAnswer((_) async => _stressDay());

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.selectMetric(TrendsMetric.stress);

      expect(controller.screenState, TrendsScreenState.stressDay);
      expect(controller.stressValueText, '32');
      expect(controller.stressZoneText, 'LOW');
      expect(controller.stressLatestText, 'latest 14:32');
      expect(controller.stressNote, 'calm day');
      expect(controller.stressHours, hasLength(24));
      expect(controller.stressDuringSleepText, '12 · low');
      expect(controller.stressDuringSleepSplitText, 'Low 70 · Med 25 · High 5');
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

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.selectMetric(TrendsMetric.stress);

      await controller.selectPeriod(TrendPeriod.week);
      expect(controller.screenState, TrendsScreenState.stressWeek);
      expect(controller.stressAverageText, '33.6');
      expect(controller.stressTodayValueText, '32');
      expect(controller.stressLowText, '6');
      expect(controller.stressMediumText, '1');
      expect(controller.stressHighText, '0');
      expect(controller.rangeLabel, 'NOV 24 – NOV 30');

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

      final controller = TrendsController(service, today: () => _dayKey);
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

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.screenState, TrendsScreenState.failed);
    });

    test('a missing API configuration reports not configured', () async {
      final service = _MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenThrow(const ApiNotConfigured());

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.load();

      expect(controller.status.value, LoadStatus.notConfigured);
      expect(controller.screenState, TrendsScreenState.notConfigured);
    });

    test('retry loads again after a failure', () async {
      final service = _MockTrendsService();
      var calls = 0;
      when(() => service.recoveryDay(any())).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw StateError('boom');
        return _recoveryDay();
      });

      final controller = TrendsController(service, today: () => _dayKey);
      await controller.load();
      expect(controller.screenState, TrendsScreenState.failed);

      await controller.retry();

      expect(controller.screenState, TrendsScreenState.recoveryDay);
      expect(controller.recoveryValueText, '78');
    });
  });
}

RecoveryDaySummary _recoveryDay({
  double? baselineAverage = 68,
  int? nightsScored = 12,
  double? hrvDelta = 8,
}) => RecoveryDaySummary(
  dayKey: _dayKey,
  readiness: 78,
  verdict: Verdict.push,
  status: ReadinessStatus.scored,
  baselineNights: 12,
  baselineAverage: baselineAverage,
  nightsScored: nightsScored,
  contributors: {
    'hrv': RecoveryContributor(value: 52, delta: hrvDelta),
    'sleeping_hr': const RecoveryContributor(value: 54, delta: -3),
    'resp_rate': const RecoveryContributor(value: 14.2, delta: 0.2),
    'sleep': const RecoveryContributor(value: 86, delta: 4),
  },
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
