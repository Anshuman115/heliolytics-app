import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';
const _previousKey = '2026-11-29';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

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
      ).recoveryYear(now: DateTime.utc(2026, 11, 30, 12));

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
      ).recoveryYear(now: DateTime.utc(2026, 11, 30, 12));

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
                'baselineNights': 26,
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
      expect(summary.baselineNights, 26);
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
      _dailyDay(shiftDayKey(from, index), sleepMins: 420),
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

void _mockSleepDay(_MockedDio mocked, {required bool truncated}) {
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
            'stages': [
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
            ],
          },
          'naps': <dynamic>[],
        },
      ],
    }),
  );
}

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
  final config = ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  );
  final signer = RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  );
  return TrendsService(
    dailyMetrics: DailyMetricsService(config, dio: dio, signer: signer),
    series: MetricSeriesService(config, dio: dio, signer: signer),
    sleep: SleepService(config, dio: dio, signer: signer),
  );
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
