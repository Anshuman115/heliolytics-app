import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';

import '../../../support/test_server.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';
const _previousKey = '2026-11-29';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('TrendsService ranges', () {
    test('a week of recovery days gives the average and band counts', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      final days = [
        _dailyDay(shiftDayKey(_dayKey, -6), readiness: 70, band: 'fair'),
        _dailyDay(shiftDayKey(_dayKey, -5), readiness: 72, band: 'fair'),
        _dailyDay(shiftDayKey(_dayKey, -4), readiness: 68, band: 'fair'),
        _dailyDay(shiftDayKey(_dayKey, -3), readiness: 74, band: 'fair'),
        _dailyDay(shiftDayKey(_dayKey, -2), readiness: 80, band: 'good'),
        _dailyDay(shiftDayKey(_dayKey, -1), readiness: 66, band: 'low'),
        _dailyDay(_dayKey, readiness: 78, band: 'good'),
      ];
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
        (server) => server.reply(200, {'days': days}),
      );

      final summary = await _service(
        mocked.dio,
      ).recoveryTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(summary.fromDayKey, from);
      expect(summary.toDayKey, _dayKey);
      expect(summary.today, 78);
      expect(summary.goodDays, 2);
      expect(summary.fairDays, 4);
      expect(summary.lowDays, 1);
      expect(summary.average, closeTo(72.5714, 0.001));
      expect(summary.points, hasLength(7));
      expect(summary.points.first.fromDayKey, from);
      expect(summary.points.first.value, 70);
      expect(summary.points.last.toDayKey, _dayKey);
      expect(summary.points.last.value, 78);
      expect(summary.bands, hasLength(7));
      expect(summary.bands[4], ReadinessBand.good);
      expect(summary.bands[5], ReadinessBand.low);
    });

    test('a paged range keeps the TODAY value from the today route', () async {
      final mocked = _mockDio();
      final rangeEnd = shiftDayKey(_dayKey, -7);
      final from = shiftDayKey(rangeEnd, -6);
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$from&to=$rangeEnd',
        (server) => server.reply(200, {
          'days': [
            for (var index = 0; index < 7; index++)
              _dailyDay(shiftDayKey(from, index), readiness: 60, band: 'fair'),
          ],
        }),
      );
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, readiness: 78, band: 'good')],
        }),
      );

      final summary = await _service(mocked.dio).recoveryTrend(
        dayKey: rangeEnd,
        period: TrendPeriod.week,
        todayDayKey: _dayKey,
      );

      expect(summary.today, 78);
      expect(summary.average, 60);
      expect(summary.points.last.value, 60);
    });

    test('six months folds 180 days into 12 buckets and skips gaps', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -179);
      final days = [
        for (var index = 0; index < 180; index++)
          if (index != 0)
            _dailyDay(
              shiftDayKey(from, index),
              readiness: shiftDayKey(from, index) == _dayKey ? 78 : 60,
              band: shiftDayKey(from, index) == _dayKey ? 'good' : 'fair',
            ),
      ];
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
        (server) => server.reply(200, {'days': days}),
      );

      final summary = await _service(
        mocked.dio,
      ).recoveryTrend(dayKey: _dayKey, period: TrendPeriod.sixMonths);

      expect(summary.points, hasLength(TrendsService.sixMonthBuckets));
      expect(summary.points.first.value, 60);
      expect(summary.points[1].fromDayKey, shiftDayKey(from, 15));
      expect(summary.points[1].toDayKey, shiftDayKey(from, 29));
      expect(summary.points.last.toDayKey, _dayKey);
      expect(summary.points.last.value, closeTo(61.2, 0.001));
      expect(summary.goodDays, 1);
      expect(summary.fairDays, 178);
    });

    test(
      'a month of sleep nights gives averages and the short count',
      () async {
        final mocked = _mockDio();
        final from = shiftDayKey(_dayKey, -29);
        final days = [
          for (var index = 0; index < 30; index++)
            _dailyDay(
              shiftDayKey(from, index),
              sleepScore: 80 + index % 3,
              sleepMins: index == 4 ? 400 : 470,
              efficiency: index == 4 ? 88 : 94,
            ),
        ];
        mocked.adapter.onGet(
          '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
          (server) => server.reply(200, {'days': days}),
        );

        final summary = await _service(
          mocked.dio,
        ).sleepTrend(dayKey: _dayKey, period: TrendPeriod.month);

        expect(summary.today, 82);
        expect(summary.averageAsleepMins, 468);
        expect(summary.averageEfficiencyPct, 94);
        expect(summary.shortNights, 1);
        expect(summary.points, hasLength(30));
      },
    );

    test('a month of stress days counts each zone', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -29);
      final days = [
        for (var index = 0; index < 30; index++)
          _dailyDay(
            shiftDayKey(from, index),
            stressAvg: index < 20
                ? 30
                : index < 28
                ? 50
                : 85,
          ),
      ];
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
        (server) => server.reply(200, {'days': days}),
      );

      final summary = await _service(
        mocked.dio,
      ).stressTrend(dayKey: _dayKey, period: TrendPeriod.month);

      expect(summary.lowDays, 20);
      expect(summary.mediumDays, 8);
      expect(summary.highDays, 2);
      expect(summary.today, 85);
      expect(summary.average, closeTo((20 * 30 + 8 * 50 + 2 * 85) / 30, 0.001));
      expect(summary.points, hasLength(30));
    });

    test('a 404 is reported and never replaced by a fixture', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(
          mocked.dio,
        ).recoveryTrend(dayKey: _dayKey, period: TrendPeriod.week),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });
  });

  group('TrendsService recovery year', () {
    test('the weekly trend arrives with today readiness', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year',
        (server) => server.reply(200, {
          'metricId': 'readiness',
          'range': 'year',
          'from': '2025-12-01',
          'to': '2026-11-30',
          'label': 'Last 12 months',
          'points': [
            {'weekStart': '2026-11-24', 'avg': 66, 'daysWithData': 7},
            {'weekStart': '2026-11-17', 'avg': 60, 'daysWithData': 5},
          ],
          'counts': {'good': 28, 'fair': 19, 'low': 5},
        }),
      );
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, readiness: 78, band: 'good')],
        }),
      );

      final summary = await _service(
        mocked.dio,
      ).metricYear('readiness', now: DateTime.utc(2026, 11, 30, 12));

      expect(summary.today, 78);
      expect(summary.trend.fromDayKey, '2025-12-01');
      expect(summary.trend.toDayKey, '2026-11-30');
      expect(summary.trend.weeksWithData, 2);
      expect(summary.trend.average, 63);
      expect(summary.trend.minAverage, 60);
      expect(summary.trend.maxAverage, 66);
      expect(summary.trend.counts.good, 28);
      expect(summary.trend.counts.low, 5);
    });

    test('a metric year reads its own route and today value', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hrv/trend?range=year',
        (server) => server.reply(200, {
          'metricId': 'hrv',
          'range': 'year',
          'from': '2025-12-01',
          'to': '2026-11-30',
          'points': [
            {'weekStart': '2026-11-24', 'avg': 48, 'daysWithData': 7},
          ],
          'counts': {'good': 0, 'fair': 0, 'low': 0},
        }),
      );
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, readiness: 78, band: 'good', hrv: 52.4)],
        }),
      );

      final summary = await _service(
        mocked.dio,
      ).metricYear('hrv', now: DateTime.utc(2026, 11, 30, 12));

      expect(summary.trend.metricId, 'hrv');
      expect(summary.trend.average, 48);
      expect(summary.today, 52);
    });

    test('a past year reads only its trend and has no TODAY value', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year&to=2025-11-30',
        (server) => server.reply(200, {
          'metricId': 'readiness',
          'range': 'year',
          'from': '2024-12-02',
          'to': '2025-11-30',
          'points': [
            {'weekStart': '2025-11-24', 'avg': 61, 'daysWithData': 7},
          ],
          'counts': {'good': 1, 'fair': 0, 'low': 0},
        }),
      );
      // No daily-metrics route is mocked: reading today's value would fail.

      final summary = await _service(mocked.dio).metricYear(
        'readiness',
        now: DateTime.utc(2026, 11, 30, 12),
        to: '2025-11-30',
      );

      expect(summary.trend.toDayKey, '2025-11-30');
      expect(summary.today, isNull);
    });

    test('an unscored today stays null beside the trend', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year',
        (server) => server.reply(200, {
          'metricId': 'readiness',
          'range': 'year',
          'from': '2025-12-01',
          'to': '2026-11-30',
          'points': <dynamic>[],
          'counts': {'good': 0, 'fair': 0, 'low': 0},
        }),
      );
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey)],
        }),
      );

      final summary = await _service(
        mocked.dio,
      ).metricYear('readiness', now: DateTime.utc(2026, 11, 30, 12));

      expect(summary.today, isNull);
      expect(summary.trend.totalWeeks, 0);
      expect(summary.trend.average, isNull);
    });
  });

  group('TrendsService recovery day', () {
    test('reads the served baseline and contributor deltas', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [
            _dailyDay(
              _dayKey,
              readiness: 78,
              band: 'good',
              hrv: 52,
              restingHr: 54,
              resp: 14.2,
              sleepScore: 86,
              verdict: 'Push',
              recoveryBaseline: {'average': 71, 'nightsScored': 26},
              components: {
                'status': 'scored',
                'baselineNights': 21,
                'flags': <String>[],
                'components': [
                  {'name': 'hrv', 'value': 52, 'delta': 6},
                  {'name': 'hrv_balance', 'value': 0.64, 'delta': null},
                  {'name': 'sleeping_hr', 'value': 54, 'delta': -3},
                  {'name': 'sleep', 'value': 86, 'delta': 9},
                  {'name': 'skin_temp', 'value': 0.19, 'delta': null},
                  {'name': 'resp_rate', 'value': 14.2, 'delta': 0.1},
                  {'name': 'load', 'value': 9.8, 'delta': -0.2},
                ],
              },
            ),
          ],
        }),
      );

      final summary = await _service(mocked.dio).recoveryDay(_dayKey);

      expect(summary.readiness, 78);
      expect(summary.verdict, Verdict.push);
      expect(summary.status, ReadinessStatus.scored);
      expect(summary.baselineNights, 21);
      expect(summary.baselineAverage, 71);
      expect(summary.nightsScored, 26);
      expect(summary.hrv.value, 52);
      expect(summary.hrv.delta, 6);
      expect(summary.restingHr.value, 54);
      expect(summary.restingHr.delta, -3);
      expect(summary.breath.value, 14.2);
      expect(summary.breath.delta, 0.1);
      expect(summary.sleep.value, 86);
      expect(summary.sleep.delta, 9);
    });

    test(
      'reads nights scored from readiness baseline nights without recoveryBaseline',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(
          '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
          (server) => server.reply(200, {
            'days': [
              _dailyDay(
                _dayKey,
                readiness: 78,
                band: 'good',
                components: {
                  'status': 'scored',
                  'baselineNights': 26,
                  'flags': <String>[],
                  'components': [
                    {'name': 'hrv', 'value': 52, 'delta': 6},
                  ],
                },
              ),
            ],
          }),
        );

        final summary = await _service(mocked.dio).recoveryDay(_dayKey);

        expect(summary.nightsScored, 26);
      },
    );

    test(
      'prefers recoveryBaseline nightsScored over readiness baseline nights',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(
          '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
          (server) => server.reply(200, {
            'days': [
              _dailyDay(
                _dayKey,
                readiness: 78,
                band: 'good',
                recoveryBaseline: {'average': 71, 'nightsScored': 25},
                components: {
                  'status': 'scored',
                  'baselineNights': 19,
                  'flags': <String>[],
                  'components': [
                    {'name': 'hrv', 'value': 52, 'delta': 6},
                  ],
                },
              ),
            ],
          }),
        );

        final summary = await _service(mocked.dio).recoveryDay(_dayKey);

        expect(summary.nightsScored, 25);
        expect(summary.baselineNights, 19);
      },
    );

    test('a missing baseline and missing contributors stay null', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [
            _dailyDay(
              _dayKey,
              readiness: 64,
              band: 'fair',
              hrv: 58,
              restingHr: 55,
              resp: 14.2,
              sleepScore: 81,
            ),
          ],
        }),
      );

      final summary = await _service(mocked.dio).recoveryDay(_dayKey);

      expect(summary.baselineAverage, isNull);
      expect(summary.nightsScored, isNull);
      expect(summary.hrv.value, 58);
      expect(summary.hrv.delta, isNull);
      expect(summary.restingHr.delta, isNull);
      expect(summary.breath.delta, isNull);
      expect(summary.sleep.value, 81);
      expect(summary.sleep.delta, isNull);
    });
  });

  group('TrendsService sleep day', () {
    test(
      'combines daily metrics, the staged session and sleep stress',
      () async {
        final mocked = _mockDio();
        _mockDailyRange(mocked, _sleepDays());
        _mockSleepDay(mocked, truncated: false);
        _mockSeries(mocked, _previousKey, [
          _sample('2026-11-29T18:00:00Z', 85),
        ]);
        _mockSeries(mocked, _dayKey, [
          _sample('2026-11-30T00:30:00Z', 25),
          _sample('2026-11-30T06:30:00Z', 85),
        ]);

        final summary = await _service(mocked.dio).sleepDay(_dayKey);

        expect(summary.score, 86);
        expect(summary.totalMins, 466);
        expect(summary.efficiencyPct, 95);
        expect(summary.inBedMins, 491);
        expect(summary.awakeMins, 25);
        expect(summary.wakeEvents, 2);
        expect(summary.naps, 0);
        expect(summary.deepMins, 98);
        expect(summary.remMins, 112);
        expect(summary.lightMins, 231);
        expect(summary.startedAt, DateTime.utc(2026, 11, 29, 17, 28));
        expect(summary.endedAt, DateTime.utc(2026, 11, 30, 1, 14));
        expect(summary.stages, hasLength(5));
        expect(summary.sleepStress.highPercent, 50);
        expect(summary.sleepStress.zone, StressZone.medium);
        expect(summary.vsPrior30AsleepMins, 46);
        expect(summary.vsPrior30Score, 9);
      },
    );

    test('a cut timeline hides the awake total and wake count', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      _mockSleepDay(mocked, truncated: true);
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.stagesTruncated, isTrue);
      expect(summary.awakeMins, isNull);
      expect(summary.wakeEvents, isNull);
      expect(summary.stages, hasLength(5));
      expect(summary.deepMins, 98);
      expect(summary.sleepStress.hasData, isFalse);
    });

    test('the night lists its naps with their start and length', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      _mockSleepDay(
        mocked,
        truncated: false,
        naps: [
          _nap('2026-11-30T08:35:00Z', '2026-11-30T09:17:00Z', totalMins: 42),
          _nap('2026-11-30T10:50:00Z', '2026-11-30T11:25:00Z', totalMins: 35),
        ],
      );
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.naps, 2);
      expect(summary.napSessions, hasLength(2));
      expect(
        summary.napSessions.first.startedAt,
        DateTime.utc(2026, 11, 30, 8, 35),
      );
      expect(summary.napSessions.first.totalMins, 42);
      expect(summary.napSessions.last.totalMins, 35);
    });

    test('served wakes stand in for a missing or cut stage timeline', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      _mockSleepDay(mocked, truncated: false, wakes: 4, withStages: false);
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.stages, isEmpty);
      expect(summary.wakeEvents, 4);
      expect(summary.deepMins, 98);
    });

    test('served wakes win over the awake stages', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      _mockSleepDay(mocked, truncated: true, wakes: 3);
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.stages, hasLength(5));
      expect(summary.wakeEvents, 3);
    });
  });

  group('TrendsService sleep day partial failures', () {
    void failRoute(_MockedDio mocked, String path) => mocked.adapter.onGet(
      '$_baseUrl$path',
      (server) => server.reply(500, {
        'error': {'code': 'internal'},
      }),
    );

    test('a failed stress series keeps the night, without stress', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      _mockSleepDay(mocked, truncated: false);
      failRoute(
        mocked,
        '/api/metrics/series?from=$_previousKey&to=$_previousKey',
      );
      _mockSeries(mocked, _dayKey, [_sample('2026-11-30T00:30:00Z', 25)]);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.startedAt, DateTime.utc(2026, 11, 29, 17, 28));
      expect(summary.vsPrior30Score, 9);
      expect(summary.sleepStress.hasData, isFalse);
    });

    test('a failed daily range keeps the night from its session', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -TrendsService.priorDays);
      failRoute(mocked, '/api/daily-metrics?from=$from&to=$_dayKey');
      _mockSleepDay(mocked, truncated: false);
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).sleepDay(_dayKey);

      expect(summary.totalMins, 466);
      expect(summary.efficiencyPct, isNull);
      expect(summary.vsPrior30Score, isNull);
    });

    test('a failed sleep read still fails', () async {
      final mocked = _mockDio();
      _mockDailyRange(mocked, _sleepDays());
      failRoute(mocked, '/api/sleep?from=$_dayKey&to=$_dayKey');
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, const []);

      await expectLater(
        _service(mocked.dio).sleepDay(_dayKey),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('TrendsService stress day', () {
    test('splits the whole day and the night, with hourly means', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, stressAvg: 32)],
        }),
      );
      _mockSleepDay(mocked, truncated: false);
      _mockSeries(mocked, _previousKey, [_sample('2026-11-29T18:00:00Z', 85)]);
      _mockSeries(mocked, _dayKey, [
        _sample('2026-11-30T00:30:00Z', 25),
        _sample('2026-11-30T06:30:00Z', 85),
      ]);

      final summary = await _service(mocked.dio).stressDay(_dayKey);

      expect(summary.average, 32);
      expect(summary.latestAt, DateTime.utc(2026, 11, 30, 6, 30));
      expect(summary.latestValue, 85);
      expect(summary.hours, hasLength(24));
      expect(summary.hours[6].value, 25);
      expect(summary.hours[12].value, 85);
      expect(summary.hours[5].value, isNull);
      expect(summary.wholeDay.minutesIn(StressZone.low), 1);
      expect(summary.wholeDay.minutesIn(StressZone.high), 1);
      expect(summary.wholeDay.percentIn(StressZone.low), 50);
      expect(summary.duringSleep.minutesIn(StressZone.low), 1);
      expect(summary.duringSleep.minutesIn(StressZone.high), 1);
      expect(summary.duringSleep.average, 55);
      expect(summary.duringSleep.zone, StressZone.medium);
      expect(summary.sleep, isNotNull);
    });

    test('buckets samples into half hours of the local day', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, stressAvg: 32)],
        }),
      );
      _mockSleepDay(mocked, truncated: false);
      _mockSeries(mocked, _previousKey, const []);
      _mockSeries(mocked, _dayKey, [
        _sample(_localIso(0, 10), 20),
        _sample(_localIso(0, 40), 40),
        _sample(_localIso(22, 40), 60),
      ]);

      final summary = await _service(mocked.dio).stressDay(_dayKey);

      expect(summary.halfHours, hasLength(48));
      expect(summary.halfHours.first.hour, 0);
      expect(summary.halfHours.first.value, 20);
      expect(summary.halfHours[1].value, 40);
      expect(summary.halfHours[2].value, isNull);
      expect(summary.halfHours[45].hour, 45);
      expect(summary.halfHours[45].value, 60);
      expect(summary.halfHours[46].value, isNull);
    });

    test('a server failure on the series route is reported', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [_dailyDay(_dayKey, stressAvg: 32)],
        }),
      );
      _mockSleepDay(mocked, truncated: false);
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/series?from=$_previousKey&to=$_previousKey',
        (server) => server.reply(500, {
          'error': {'code': 'internal'},
        }),
      );
      _mockSeries(mocked, _dayKey, const []);

      await expectLater(
        _service(mocked.dio).stressDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });

  group('TrendsService temp', () {
    test(
      'the day frame joins the deviation, its minute series and the nights in '
      'range',
      () async {
        final mocked = _mockDio();
        final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
        _mockRecentDays(mocked, [
          for (var index = 0; index < 30; index++)
            _dailyDay(
              shiftDayKey(from, index),
              skinTemp: index < 24 ? 0.2 : 0.9,
            ),
        ]);
        _mockSeriesMetric(mocked, _dayKey, 'skinTemp', [0.1, 0.3, -0.2]);

        final summary = await _service(mocked.dio).tempDay(_dayKey);

        expect(summary.minute.value, 0.9);
        expect(summary.minute.average, closeTo(0.0667, 0.001));
        expect(summary.minute.min, -0.2);
        expect(summary.minute.max, 0.3);
        expect(summary.minute.points, 3);
        expect(summary.minute.chart, hasLength(3));
        expect(summary.minute.chart.first.x, 330);
        expect(summary.minute.chart.last.x, 332);
        expect(summary.minute.baseline, closeTo(0.34, 0.001));
        expect(summary.nightsInRange, 24);
      },
    );

    test('a day with no skin temp packet keeps the spread null', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
      _mockRecentDays(mocked, [
        for (var index = 0; index < 30; index++)
          _dailyDay(shiftDayKey(from, index)),
      ]);
      _mockSeriesMetric(mocked, _dayKey, 'skinTemp', const []);

      final summary = await _service(mocked.dio).tempDay(_dayKey);

      expect(summary.minute.value, isNull);
      expect(summary.minute.average, isNull);
      expect(summary.minute.points, 0);
      expect(summary.minute.baseline, isNull);
      expect(summary.nightsInRange, isNull);
    });

    test('the week keeps each day deviation and skips a null day', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockRange(mocked, from, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            skinTemp: index == 0 ? null : index * 0.1,
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).tempTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(trend.today, closeTo(0.6, 0.001));
      expect(trend.average, closeTo(0.35, 0.001));
      expect(trend.daysWithData, 6);
      expect(trend.points, hasLength(7));
      expect(trend.points.first.value, isNull);
      expect(trend.points.last.value, closeTo(0.6, 0.001));
      expect(trend.dailyValues, hasLength(7));
      expect(trend.dailyValues.first, isNull);
      expect(trend.dailyValues.last, closeTo(0.6, 0.001));
    });
  });

  group('TrendsService load', () {
    test(
      'the day frame combines the load, steps and heart rate zones',
      () async {
        final mocked = _mockDio();
        final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
        _mockRecentDays(mocked, [
          for (var index = 0; index < 29; index++)
            _dailyDay(shiftDayKey(from, index), trainingLoad: 10),
          _dailyDay(_dayKey, trainingLoad: 12, steps: 11240),
        ]);
        _mockHr(mocked, _dayKey, [100, 150, 180]);

        final summary = await _service(mocked.dio).loadDay(_dayKey);
        final baseline = (29 * 10 + 12) / 30;

        expect(summary.metric.value, 12);
        expect(summary.metric.baseline, closeTo(baseline, 0.001));
        expect(summary.metric.delta, closeTo(12 - baseline, 0.001));
        expect(summary.steps, 11240);
        expect(summary.zones1to3Sec, 120);
        expect(summary.zones4to5Sec, 60);
      },
    );

    test('a day with no load has no value, not a zero, and no zones', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
      _mockRecentDays(mocked, [
        for (var index = 0; index < 30; index++)
          _dailyDay(shiftDayKey(from, index)),
      ]);
      _mockHr(mocked, _dayKey, const []);

      final summary = await _service(mocked.dio).loadDay(_dayKey);

      expect(summary.metric.value, isNull);
      expect(summary.metric.baseline, isNull);
      expect(summary.metric.delta, isNull);
      expect(summary.steps, isNull);
      expect(summary.zones1to3Sec, isNull);
      expect(summary.zones4to5Sec, isNull);
    });

    test('the week leaves a day with no load out of its average', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockRange(mocked, from, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            trainingLoad: index == 0 ? null : index * 2.0,
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).loadTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(trend.today, 12);
      expect(trend.average, 7);
      expect(trend.min, 2);
      expect(trend.max, 12);
      expect(trend.daysWithData, 6);
      expect(trend.points.first.value, isNull);
      expect(trend.dailyValues, hasLength(7));
      expect(trend.dailyValues.first, isNull);
      expect(trend.dailyValues.last, 12);
    });
  });

  group('TrendsService calories', () {
    test(
      'the day frame keeps the workouts apart from the whole day total',
      () async {
        final mocked = _mockDio();
        final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
        _mockRecentDays(mocked, [
          for (var index = 0; index < 29; index++)
            _dailyDay(shiftDayKey(from, index), workoutCalories: 500),
          _dailyDay(
            _dayKey,
            workoutCalories: 540,
            workoutCount: 2,
            dayCaloriesKcal: 2480,
          ),
        ]);
        _mockActivities(mocked, _dayKey, [
          _activity(sportName: 'Running', calories: 412),
          _activity(
            sportName: 'Yoga',
            calories: 128,
            startedAt: '2026-11-30T03:00:00Z',
          ),
          _activity(sportName: 'Walking', calories: 50, kind: 'auto'),
          _activity(sportName: 'Stretch'),
        ]);

        final summary = await _service(mocked.dio).caloriesDay(_dayKey);
        final baseline = (29 * 500 + 540) / 30;

        expect(summary.metric.value, 540);
        expect(summary.metric.baseline, closeTo(baseline, 0.001));
        expect(summary.metric.delta, closeTo(540 - baseline, 0.001));
        expect(summary.workoutCount, 2);
        expect(summary.dayTotalKcal, 2480);
        expect(summary.workouts, hasLength(2));
        expect(summary.workouts.first.sportName, 'Running');
        expect(summary.workouts.first.kcal, 412);
        expect(summary.workouts.last.sportName, 'Yoga');
        expect(summary.workouts.last.kcal, 128);
      },
    );

    test('the week counts a null workout day as zero', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockRange(mocked, from, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            workoutCalories: index == 0
                ? null
                : [300, 400, 500, 600, 700, 540][index - 1],
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).caloriesTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(trend.today, 540);
      expect(trend.average, closeTo(3040 / 7, 0.001));
      expect(trend.daysWithData, 7);
      expect(trend.points.first.value, 0);
      expect(trend.points.last.value, 540);
      expect(trend.dailyValues, hasLength(7));
      expect(trend.dailyValues.first, isNull);
      expect(trend.dailyValues.last, 540);
    });
  });

  group('TrendsService avg hr', () {
    test('the day frame takes the served average and minute summary', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
      _mockRecentDays(mocked, [
        for (var index = 0; index < 29; index++)
          _dailyDay(shiftDayKey(from, index), avgHr: 64),
        _dailyDay(_dayKey, avgHr: 68),
      ]);
      _mockHr(
        mocked,
        _dayKey,
        [60, 70, 80],
        avgBpm: 68,
        minBpm: 48,
        maxBpm: 176,
        pointCount: 1280,
      );

      final summary = await _service(mocked.dio).avgHrDay(_dayKey);

      expect(summary.metric.value, 68);
      expect(summary.metric.average, 68);
      expect(summary.metric.min, 48);
      expect(summary.metric.max, 176);
      expect(summary.metric.points, 1280);
      expect(summary.metric.chart, hasLength(3));
      expect(summary.metric.chart.first.x, 330);
      expect(summary.mean, closeTo(64.13, 0.01));
      expect(summary.chip, AvgHrChip.normal);
    });

    test('a day above the 30-day mean by more than 5 is high', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
      _mockRecentDays(mocked, [
        for (var index = 0; index < 29; index++)
          _dailyDay(shiftDayKey(from, index), avgHr: 60),
        _dailyDay(_dayKey, avgHr: 68),
      ]);
      _mockHr(mocked, _dayKey, [68]);

      final summary = await _service(mocked.dio).avgHrDay(_dayKey);

      expect(summary.chip, AvgHrChip.high);
    });

    test('without a served summary the samples give the spread', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
      _mockRecentDays(mocked, [
        for (var index = 0; index < 30; index++)
          _dailyDay(shiftDayKey(from, index)),
      ]);
      _mockHr(mocked, _dayKey, [60, 70, 80]);

      final summary = await _service(mocked.dio).avgHrDay(_dayKey);

      expect(summary.metric.value, isNull);
      expect(summary.metric.average, 70);
      expect(summary.metric.min, 60);
      expect(summary.metric.max, 80);
      expect(summary.metric.points, 3);
      expect(summary.chip, isNull);
    });
  });

  group('TrendsService sleep rows', () {
    test(
      'the sleep hrs day frame shows the score and last night rows',
      () async {
        final mocked = _mockDio();
        _mockRecentDays(mocked, _sleepNightDays());
        _mockSleepDay(mocked, truncated: false);

        final summary = await _service(mocked.dio).sleepHrsDay(_dayKey);
        final baseline = (29 * 440 + 466) / 30;

        expect(summary.metric.value, 466);
        expect(summary.metric.baseline, closeTo(baseline, 0.001));
        expect(summary.metric.delta, closeTo(466 - baseline, 0.001));
        expect(summary.night.score, 86);
        expect(summary.night.asleepMins, 466);
        expect(summary.night.awakeMins, 25);
        expect(summary.night.inBedMins, 491);
        expect(summary.night.deepPlusRemMins, 210);
        expect(summary.night.efficiencyPct, 95);
        expect(summary.night.lightsOutAt, DateTime.utc(2026, 11, 29, 17, 28));
        expect(summary.night.wokeAt, DateTime.utc(2026, 11, 30, 1, 14));
      },
    );

    test('the in bed day frame uses time in bed for its value', () async {
      final mocked = _mockDio();
      _mockRecentDays(mocked, _sleepNightDays());
      _mockSleepDay(mocked, truncated: false);

      final summary = await _service(mocked.dio).inBedDay(_dayKey);
      final baseline = (29 * 470 + 491) / 30;

      expect(summary.metric.value, 491);
      expect(summary.metric.baseline, closeTo(baseline, 0.001));
      expect(summary.metric.delta, closeTo(491 - baseline, 0.001));
      expect(summary.night.asleepMins, 466);
      expect(summary.night.inBedMins, 491);
    });

    test('the efficiency day frame uses the served percentage', () async {
      final mocked = _mockDio();
      _mockRecentDays(mocked, _sleepNightDays());
      _mockSleepDay(mocked, truncated: false);

      final summary = await _service(mocked.dio).efficiencyDay(_dayKey);
      final baseline = (29 * 92 + 95) / 30;

      expect(summary.metric.value, 95);
      expect(summary.metric.baseline, closeTo(baseline, 0.001));
      expect(summary.metric.delta, closeTo(95 - baseline, 0.001));
      expect(summary.night.deepPlusRemMins, 210);
      expect(summary.night.efficiencyPct, 95);
      expect(summary.chip, EfficiencyChip.good);
    });

    test('the sleep hrs and in bed week ranges keep minutes', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockRange(mocked, from, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            sleepMins: 400 + index * 10,
            inBed: 430 + index * 10,
          ),
      ]);
      final service = _service(mocked.dio);

      final asleep = await service.sleepHrsTrend(
        dayKey: _dayKey,
        period: TrendPeriod.week,
      );
      final inBed = await service.inBedTrend(
        dayKey: _dayKey,
        period: TrendPeriod.week,
      );

      expect(asleep.today, 460);
      expect(asleep.average, 430);
      expect(inBed.today, 490);
      expect(inBed.average, 460);
    });
  });

  group('StressZoneBreakdown', () {
    test('counts minutes, rounds shares and takes the mean zone', () {
      final breakdown = StressZoneBreakdown.fromSamples([
        _healthSample('2026-11-30T00:00:00Z', 20),
        _healthSample('2026-11-30T00:01:00Z', 30),
        _healthSample('2026-11-30T00:02:00Z', 50),
        _healthSample('2026-11-30T00:03:00Z', 90),
      ]);

      expect(breakdown.total, 4);
      expect(breakdown.minutesIn(StressZone.low), 2);
      expect(breakdown.minutesIn(StressZone.medium), 1);
      expect(breakdown.minutesIn(StressZone.high), 1);
      expect(breakdown.percentIn(StressZone.low), 50);
      expect(breakdown.percentIn(StressZone.medium), 25);
      expect(breakdown.percentIn(StressZone.high), 25);
      expect(breakdown.average, 47.5);
      expect(breakdown.zone, StressZone.medium);
      expect(breakdown.highPercent, 25);
    });
  });
}

Map<String, dynamic> _dailyDay(
  String dayKey, {
  int? readiness,
  String? band,
  int? sleepScore,
  int? sleepMins,
  int? efficiency,
  int? inBed,
  int? wakeMins,
  int? deep,
  int? rem,
  int? light,
  double? stressAvg,
  double? hrv,
  double? restingHr,
  double? resp,
  double? avgHr,
  int? steps,
  double? skinTemp,
  double? trainingLoad,
  int? workoutCalories,
  int? dayCaloriesKcal,
  int workoutCount = 0,
  String? verdict,
  Map<String, dynamic>? components,
  Map<String, dynamic>? recoveryBaseline,
}) => {
  'dayKey': dayKey,
  'readiness': readiness,
  'readinessBand': band,
  'readinessComponents': components,
  'recoveryBaseline': recoveryBaseline,
  'verdict': verdict,
  'hrvRmssd': hrv,
  'restingHr': restingHr,
  'respRate': resp,
  'avgHr': avgHr,
  'steps': steps,
  'skinTempDeviationC': skinTemp,
  'trainingLoad': trainingLoad,
  'workoutCalories': workoutCalories,
  'dayCaloriesKcal': dayCaloriesKcal,
  'workoutCount': workoutCount,
  'sleepScore': sleepScore,
  'sleepMins': sleepMins,
  'sleepDeepMins': deep,
  'sleepRemMins': rem,
  'sleepLightMins': light,
  'sleepWakeMins': wakeMins,
  'timeInBedMins': inBed,
  'sleepEfficiencyPct': efficiency,
  'stressAvg': stressAvg,
};

List<Map<String, dynamic>> _sleepDays() {
  final from = shiftDayKey(_dayKey, -TrendsService.priorDays);
  return [
    for (var index = 0; index < TrendsService.priorDays; index++)
      _dailyDay(shiftDayKey(from, index), sleepMins: 420, sleepScore: 77),
    _dailyDay(
      _dayKey,
      sleepScore: 86,
      sleepMins: 466,
      efficiency: 95,
      inBed: 491,
      wakeMins: 25,
      deep: 98,
      rem: 112,
      light: 231,
    ),
  ];
}

void _mockDailyRange(_MockedDio mocked, List<Map<String, dynamic>> days) {
  final from = shiftDayKey(_dayKey, -TrendsService.priorDays);
  mocked.adapter.onGet(
    '$_baseUrl/api/daily-metrics?from=$from&to=$_dayKey',
    (server) => server.reply(200, {'days': days}),
  );
}

void _mockRange(
  _MockedDio mocked,
  String from,
  List<Map<String, dynamic>> days, {
  String? to,
}) {
  mocked.adapter.onGet(
    '$_baseUrl/api/daily-metrics?from=$from&to=${to ?? _dayKey}',
    (server) => server.reply(200, {'days': days}),
  );
}

void _mockRecentDays(_MockedDio mocked, List<Map<String, dynamic>> days) {
  _mockRange(mocked, shiftDayKey(_dayKey, 1 - TrendsService.priorDays), days);
}

void _mockSeriesMetric(
  _MockedDio mocked,
  String dayKey,
  String metric,
  List<num> values,
) {
  mocked.adapter.onGet(
    '$_baseUrl/api/metrics/series?from=$dayKey&to=$dayKey',
    (server) => server.reply(200, {
      'days': [
        {
          'dayKey': dayKey,
          'metric': metric,
          'startTime': '2026-11-30T00:00:00Z',
          'offsets': [
            for (var index = 0; index < values.length; index++) index * 60,
          ],
          'values': values,
        },
      ],
    }),
  );
}

void _mockHr(
  _MockedDio mocked,
  String dayKey,
  List<int> bpms, {
  int? avgBpm,
  int? minBpm,
  int? maxBpm,
  int? pointCount,
}) {
  mocked.adapter.onGet(
    '$_baseUrl/api/metrics/hr?from=$dayKey&to=$dayKey',
    (server) => server.reply(200, {
      'days': [
        {
          'dayKey': dayKey,
          'startTime': '2026-11-30T00:00:00Z',
          'offsets': [
            for (var index = 0; index < bpms.length; index++) index * 60,
          ],
          'values': bpms,
        },
      ],
      if (avgBpm != null)
        'minuteSummary': {
          'avgBpm': avgBpm,
          'minBpm': minBpm,
          'maxBpm': maxBpm,
          'pointCount': pointCount,
        },
    }),
  );
}

void _mockActivities(
  _MockedDio mocked,
  String dayKey,
  List<Map<String, dynamic>> activities,
) {
  mocked.adapter.onGet(
    '$_baseUrl/api/activities?from=$dayKey&to=$dayKey',
    (server) => server.reply(200, {'activities': activities}),
  );
}

Map<String, dynamic> _activity({
  required String sportName,
  int? calories,
  String kind = 'workout',
  String startedAt = '2026-11-30T01:00:00Z',
}) => {
  'kind': kind,
  'dayKey': _dayKey,
  'startedAt': startedAt,
  'endedAt': '2026-11-30T02:00:00Z',
  'durationSec': 3600,
  'sportType': 1,
  'sportName': sportName,
  'hasDetail': false,
  'calories': calories,
};

List<Map<String, dynamic>> _sleepNightDays() {
  final from = shiftDayKey(_dayKey, 1 - TrendsService.priorDays);
  return [
    for (var index = 0; index < TrendsService.priorDays - 1; index++)
      _dailyDay(
        shiftDayKey(from, index),
        sleepMins: 440,
        inBed: 470,
        efficiency: 92,
      ),
    _dailyDay(
      _dayKey,
      sleepScore: 86,
      sleepMins: 466,
      efficiency: 95,
      inBed: 491,
      wakeMins: 25,
      deep: 98,
      rem: 112,
      light: 231,
    ),
  ];
}

void _mockSleepDay(
  _MockedDio mocked, {
  required bool truncated,
  int? wakes,
  bool withStages = true,
  List<Map<String, dynamic>> naps = const [],
}) {
  mocked.adapter.onGet(
    '$_baseUrl/api/sleep?from=$_dayKey&to=$_dayKey',
    (server) => server.reply(200, {
      'days': [
        {
          'dayKey': _dayKey,
          'main': {
            'startedAt': '2026-11-29T17:28:00Z',
            'endedAt': '2026-11-30T01:14:00Z',
            'score': 86,
            'totalMins': 466,
            'deepMins': 98,
            'remMins': 112,
            'lightMins': 231,
            'wakeMins': 25,
            'stagesTruncated': truncated,
            if (wakes != null) 'wakes': wakes,
            'stages': withStages
                ? [
                    {
                      'start': '2026-11-29T17:28:00Z',
                      'end': '2026-11-29T18:00:00Z',
                      'type': 4,
                    },
                    {
                      'start': '2026-11-29T18:00:00Z',
                      'end': '2026-11-29T18:10:00Z',
                      'type': 7,
                    },
                    {
                      'start': '2026-11-29T18:10:00Z',
                      'end': '2026-11-29T19:00:00Z',
                      'type': 5,
                    },
                    {
                      'start': '2026-11-29T19:00:00Z',
                      'end': '2026-11-29T19:05:00Z',
                      'type': 7,
                    },
                    {
                      'start': '2026-11-29T19:05:00Z',
                      'end': '2026-11-30T01:14:00Z',
                      'type': 4,
                    },
                  ]
                : <dynamic>[],
          },
          'naps': naps,
        },
      ],
    }),
  );
}

Map<String, dynamic> _nap(
  String startedAt,
  String endedAt, {
  required int totalMins,
}) => {
  'startedAt': startedAt,
  'endedAt': endedAt,
  'score': null,
  'totalMins': totalMins,
  'deepMins': 0,
  'remMins': 8,
  'lightMins': totalMins - 8,
  'wakeMins': 0,
  'stagesTruncated': false,
  'stages': <dynamic>[],
};

void _mockSeries(
  _MockedDio mocked,
  String dayKey,
  List<Map<String, dynamic>> samples,
) {
  mocked.adapter.onGet(
    '$_baseUrl/api/metrics/series?from=$dayKey&to=$dayKey',
    (server) => server.reply(200, {
      'days': [
        for (final sample in samples)
          {
            'dayKey': dayKey,
            'metric': 'stress',
            'startTime': sample['at'],
            'offsets': [0],
            'values': [sample['value']],
          },
      ],
    }),
  );
}

Map<String, dynamic> _sample(String at, num value) => {
  'at': at,
  'value': value,
};

/// A UTC instant whose local wall-clock time is [hour]:[minute].
String _localIso(int hour, int minute) =>
    DateTime(2026, 11, 30, hour, minute).toUtc().toIso8601String();

HealthSample _healthSample(String at, double value) => HealthSample(
  metric: HealthSeries.stress,
  dayKey: _dayKey,
  sampledAt: DateTime.parse(at),
  value: value,
);

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

TrendsService _service(Dio dio) {
  final config = testServer(url: _baseUrl);
  return TrendsService(
    dailyMetrics: DailyMetricsService(config, dio: dio),
    series: MetricSeriesService(config, dio: dio),
    sleep: SleepService(config, dio: dio),
    activities: ActivitiesService(config, dio: dio),
  );
}
