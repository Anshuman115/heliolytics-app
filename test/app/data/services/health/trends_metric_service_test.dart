import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('HrvTrendService', () {
    test('the day summary keeps the daily value and the series spread', () async {
      final mocked = _mockDio();
      _mockDaily(mocked, [_dailyDay(_dayKey, hrv: 52)]);
      _mockSeries(mocked, _dayKey, _dayKey, [
        _series('hrv', _dayKey, '2026-11-30T00:00:00Z', [38, 52, 61]),
      ]);

      final day = await _service(mocked.dio).hrvDay(_dayKey);

      expect(day.value, 52);
      expect(day.average, closeTo(50.333, 0.001));
      expect(day.min, 38);
      expect(day.max, 61);
      expect(day.points, 3);
      expect(day.chart.first.x, 330);
      expect(day.chart.last.x, 332);
    });

    test('a range keeps the served daily values per day', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockDaily(mocked, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            hrv: index == 0 ? null : 40 + index.toDouble(),
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).hrvTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(trend.fromDayKey, from);
      expect(trend.today, 46);
      expect(trend.average, closeTo(43.5, 0.001));
      expect(trend.min, 41);
      expect(trend.max, 46);
      expect(trend.daysWithData, 6);
      expect(trend.points, hasLength(7));
      expect(trend.points.first.value, isNull);
      expect(trend.points.last.value, 46);
    });

    test('a series failure keeps the daily summary and flags it', () async {
      final mocked = _mockDio();
      _mockDaily(mocked, [_dailyDay(_dayKey, hrv: 52, band: 'good')]);
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/series?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(500, {
          'error': {'code': 'internal'},
        }),
      );

      final day = await _service(mocked.dio).hrvDay(_dayKey);

      expect(day.value, 52);
      expect(day.seriesFailed, isTrue);
      expect(day.average, isNull);
      expect(day.points, 0);
      expect(day.chart, isEmpty);
      expect(day.hasDay, isTrue);
      expect(day.band, ReadinessBand.good);
    });

    test('a day without a daily row is no day data, not a missing reading',
        () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {'days': const []}),
      );
      _mockSeries(mocked, _dayKey, _dayKey, const []);

      final day = await _service(mocked.dio).hrvDay(_dayKey);

      expect(day.value, isNull);
      expect(day.hasDay, isFalse);
      expect(day.band, isNull);
      expect(day.seriesFailed, isFalse);
    });

    test('a stored day without an HRV reading keeps hasDay true', () async {
      final mocked = _mockDio();
      _mockDaily(mocked, [_dailyDay(_dayKey)]);
      _mockSeries(mocked, _dayKey, _dayKey, const []);

      final day = await _service(mocked.dio).hrvDay(_dayKey);

      expect(day.value, isNull);
      expect(day.hasDay, isTrue);
      expect(day.points, 0);
    });
  });

  group('RhrTrendService', () {
    test('the day frame carries the 30-day mean and the move', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -29);
      _mockDaily(mocked, [
        for (var index = 0; index < 29; index++)
          _dailyDay(shiftDayKey(from, index), restingHr: 56),
        _dailyDay(_dayKey, restingHr: 54),
      ]);

      final day = await _service(mocked.dio).rhrDay(_dayKey);

      expect(day.value, 54);
      expect(day.baseline, closeTo(55.9333, 0.001));
      expect(day.delta, closeTo(-1.9333, 0.001));
    });

    test('the range averages only the days with a reading', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockDaily(mocked, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            restingHr: index == 2 ? null : 50 + index.toDouble(),
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).rhrTrend(dayKey: _dayKey, period: TrendPeriod.week);

      expect(trend.daysWithData, 6);
      expect(trend.min, 50);
      expect(trend.max, 56);
      expect(trend.today, 56);
    });
  });

  group('HeartRateTrendService', () {
    test('the day uses the served latest reading and minute summary', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [
            {
              'dayKey': _dayKey,
              'startTime': '2026-11-30T00:00:00Z',
              'offsets': [0, 60],
              'values': [53, 142],
            },
          ],
          'latest': {
            'bpm': 68,
            'sampledAt': '2026-11-30T09:02:00Z',
            'source': '0x57',
          },
          'minuteSummary': {
            'avgBpm': 68,
            'minBpm': 53,
            'maxBpm': 142,
            'pointCount': 964,
          },
        }),
      );

      final day = await _service(mocked.dio).heartRateDay(_dayKey);

      expect(day.value, 68);
      expect(day.average, 68);
      expect(day.min, 53);
      expect(day.max, 142);
      expect(day.points, 964);
      expect(day.latestAt, DateTime.utc(2026, 11, 30, 9, 2));
      expect(day.chart.map((point) => point.value), [53, 142]);
    });

    test('a missing summary falls back to the packets', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'days': [
            {
              'dayKey': _dayKey,
              'startTime': '2026-11-30T00:00:00Z',
              'offsets': [0, 60, 120],
              'values': [50, 60, 70],
            },
          ],
        }),
      );

      final day = await _service(mocked.dio).heartRateDay(_dayKey);

      expect(day.value, isNull);
      expect(day.average, 60);
      expect(day.min, 50);
      expect(day.max, 70);
      expect(day.points, 3);
    });
  });

  group('Spo2TrendService', () {
    test('the day frame uses the served average and the series', () async {
      final mocked = _mockDio();
      _mockDaily(mocked, [_dailyDay(_dayKey, spo2: 97)]);
      _mockSeries(mocked, _dayKey, _dayKey, [
        _series('spo2', _dayKey, '2026-11-30T00:00:00Z', [94, 97, 99]),
      ]);

      final day = await _service(mocked.dio).spo2Day(_dayKey);

      expect(day.value, 97);
      expect(day.average, closeTo(96.666, 0.001));
      expect(day.min, 94);
      expect(day.max, 99);
      expect(day.points, 3);
    });

    test('the month frame summarises the served daily averages', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -29);
      _mockDaily(mocked, [
        for (var index = 0; index < 30; index++)
          _dailyDay(
            shiftDayKey(from, index),
            spo2: index == 4 ? null : 95 + (index % 4).toDouble(),
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).spo2Trend(dayKey: _dayKey, period: TrendPeriod.month);

      expect(trend.daysWithData, 29);
      expect(trend.min, 95);
      expect(trend.max, 98);
      expect(trend.points, hasLength(30));
      expect(trend.points[4].value, isNull);
    });
  });

  group('BreathTrendService', () {
    test('the day frame uses the served rate and the series', () async {
      final mocked = _mockDio();
      _mockDaily(mocked, [_dailyDay(_dayKey, resp: 14.2)]);
      _mockSeries(mocked, _dayKey, _dayKey, [
        _series('resp', _dayKey, '2026-11-30T00:00:00Z', [12, 14.2, 17]),
      ]);

      final day = await _service(mocked.dio).breathDay(_dayKey);

      expect(day.value, 14.2);
      expect(day.average, closeTo(14.4, 0.001));
      expect(day.min, 12);
      expect(day.max, 17);
      expect(day.points, 3);
    });

    test('the month frame summarises the served daily values', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -29);
      _mockDaily(mocked, [
        for (var index = 0; index < 30; index++)
          _dailyDay(
            shiftDayKey(from, index),
            resp: index == 4 ? null : 13 + (index % 4).toDouble(),
          ),
      ]);

      final trend = await _service(
        mocked.dio,
      ).breathTrend(dayKey: _dayKey, period: TrendPeriod.month);

      expect(trend.daysWithData, 29);
      expect(trend.min, 13);
      expect(trend.max, 16);
      expect(trend.points, hasLength(30));
      expect(trend.points[4].value, isNull);
    });
  });

  group('SdnnTrendService', () {
    test('the summary, the series means and RMSSD share the range', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockDaily(mocked, [
        for (var index = 0; index < 7; index++)
          _dailyDay(
            shiftDayKey(from, index),
            hrv: 45 + index.toDouble(),
            sdnn: index == 6
                ? {
                    'todayMs': 41,
                    'avg7Ms': 39.9,
                    'avg30Ms': 39.7,
                    'days7': 7,
                    'days30': 30,
                    'usualLow7Ms': 32,
                    'usualHigh7Ms': 46,
                    'usualLow30Ms': 32,
                    'usualHigh30Ms': 46,
                  }
                : null,
          ),
      ]);
      _mockSeries(mocked, from, _dayKey, [
        _series('sdnn', from, '2026-11-24T00:00:00Z', [40, 42]),
        _series('sdnn', _dayKey, '2026-11-30T00:00:00Z', [41]),
        _series('hrv', _dayKey, '2026-11-30T00:00:00Z', [52]),
      ]);

      final data = await _service(
        mocked.dio,
      ).sdnn(dayKey: _dayKey, period: TrendPeriod.week);

      expect(data.hasSummary, isTrue);
      expect(data.summary?.todayMs, 41);
      expect(data.summary?.usualLow7Ms, 32);
      expect(data.points, hasLength(7));
      expect(data.points.first.value, 41);
      expect(data.points.last.value, 41);
      expect(data.rmssd.today, 51);
      expect(data.rmssd.points, hasLength(7));
    });

    test('without hrvSdnn the screen reports no data', () async {
      final mocked = _mockDio();
      final from = shiftDayKey(_dayKey, -6);
      _mockDaily(mocked, [
        for (var index = 0; index < 7; index++)
          _dailyDay(shiftDayKey(from, index), hrv: 45),
      ]);
      _mockSeries(mocked, from, _dayKey, const []);

      final data = await _service(
        mocked.dio,
      ).sdnn(dayKey: _dayKey, period: TrendPeriod.week);

      expect(data.hasSummary, isFalse);
      expect(data.points.every((point) => point.value == null), isTrue);
    });
  });
}

Map<String, dynamic> _dailyDay(
  String dayKey, {
  double? hrv,
  double? restingHr,
  double? spo2,
  double? resp,
  Map<String, dynamic>? sdnn,
  String? band,
}) => {
  'dayKey': dayKey,
  'hrvRmssd': hrv,
  'hrvSdnn': sdnn,
  'restingHr': restingHr,
  'spo2Avg': spo2,
  'respRate': resp,
  'readinessBand': band,
};

Map<String, dynamic> _series(
  String metric,
  String dayKey,
  String startTime,
  List<num> values,
) => {
  'dayKey': dayKey,
  'metric': metric,
  'startTime': startTime,
  'offsets': [for (var index = 0; index < values.length; index++) index * 60],
  'values': values,
};

void _mockDaily(_MockedDio mocked, List<Map<String, dynamic>> days) {
  final from = days.first['dayKey'] as String;
  final to = days.last['dayKey'] as String;
  mocked.adapter.onGet(
    '$_baseUrl/api/daily-metrics?from=$from&to=$to',
    (server) => server.reply(200, {'days': days}),
  );
}

void _mockSeries(
  _MockedDio mocked,
  String from,
  String to,
  List<Map<String, dynamic>> packets,
) {
  mocked.adapter.onGet(
    '$_baseUrl/api/metrics/series?from=$from&to=$to',
    (server) => server.reply(200, {'days': packets}),
  );
}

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
    activities: ActivitiesService(config, dio: dio, signer: signer),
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
