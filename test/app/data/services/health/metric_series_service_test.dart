import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/models/hr_detail.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('MetricSeriesService', () {
    test('heart rate expands offsets into UTC timestamps', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00+05:30',
                'offsets': [0, 60],
                'values': [58, 61.6],
              },
            ],
          });
        },
      );

      final samples = await _service(mocked.dio).fetchHeartRateForDay(_dayKey);

      expect(samples, hasLength(2));
      expect(samples.first.sampledAt, DateTime.utc(2026, 7, 31, 18, 30));
      expect(samples.first.sampledAt.isUtc, isTrue);
      expect(samples.last.sampledAt, DateTime.utc(2026, 7, 31, 18, 31));
      expect(samples.map((s) => s.bpm), [58, 61]);
    });

    test('series with an unknown metric is malformed', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/series?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0],
                'values': [12.5],
                'metric': 'not_a_series',
              },
            ],
          });
        },
      );

      await expectLater(
        _service(mocked.dio).fetchSeriesForDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('mismatched compact arrays are malformed', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/temperature?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0, 60],
                'values': [31.2],
              },
            ],
          });
        },
      );

      await expectLater(
        _service(mocked.dio).fetchTemperatureForDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('a 500 response is a server error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/series?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(500, {
            'error': {'code': 'boom'},
          });
        },
      );

      await expectLater(
        _service(mocked.dio).fetchSeriesForDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('series expands a known metric', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/series?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0],
                'values': [42.4],
                'metric': 'hrv',
              },
            ],
          });
        },
      );

      final samples = await _service(mocked.dio).fetchSeriesForDay(_dayKey);

      expect(samples.single.metric, HealthSeries.hrv);
      expect(samples.single.value, 42.4);
    });
  });

  group('hr detail', () {
    test('parses the latest, summary, window and spot readings', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0, 3600],
                'values': [61, 72.5],
              },
            ],
            'latest': {
              'bpm': 78,
              'sampledAt': '2026-08-01T09:02:00Z',
              'source': '0x57',
            },
            'minuteSummary': {
              'avgBpm': 76,
              'minBpm': 52,
              'maxBpm': 167,
              'pointCount': 288,
            },
            'secondBySecond': {
              'from': '2026-08-01T04:50:00Z',
              'to': '2026-08-01T05:00:00Z',
              'maxBpm': 131,
              'minBpm': 88,
              'points': [
                {'bpm': 131, 'sampledAt': '2026-08-01T04:57:00Z'},
                {'bpm': 88, 'sampledAt': '2026-08-01T04:50:00Z'},
              ],
            },
            'spotReadings': [
              {
                'kind': 'heartRate',
                'sampledAt': '2026-08-01T03:44:00Z',
                'value': 72,
                'unit': 'bpm',
                'source': '0x02',
              },
              {
                'kind': 'stress',
                'sampledAt': '2026-08-01T09:32:00Z',
                'value': 34,
              },
            ],
          });
        },
      );

      final detail = await _service(mocked.dio).fetchHrDetail(_dayKey);

      expect(detail.minuteSamples, hasLength(2));
      expect(detail.minuteSamples.last.bpm, 72);
      expect(detail.latest?.bpm, 78);
      expect(detail.latest?.source, '0x57');
      expect(detail.latest?.sampledAt, DateTime.utc(2026, 8, 1, 9, 2));
      expect(detail.minuteSummary?.avgBpm, 76);
      expect(detail.minuteSummary?.pointCount, 288);
      expect(detail.secondBySecond?.maxBpm, 131);
      expect(detail.secondBySecond?.points, hasLength(2));
      expect(detail.secondBySecond?.points.first.bpm, 131);
      expect(detail.spotReadings, hasLength(2));
      expect(detail.spotReadings!.first.kind, SpotReadingKind.heartRate);
      expect(detail.spotReadings!.last.kind, SpotReadingKind.stress);
      expect(detail.spotReadings!.last.value, 34);
    });

    test('absent detail fields stay null and empty spots stay empty', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0],
                'values': [61],
              },
            ],
            'spotReadings': [],
          });
        },
      );

      final detail = await _service(mocked.dio).fetchHrDetail(_dayKey);

      expect(detail.latest, isNull);
      expect(detail.minuteSummary, isNull);
      expect(detail.secondBySecond, isNull);
      expect(detail.spotReadings, isEmpty);
    });

    test('sends the detail window as ISO instants', () async {
      final mocked = _mockDio();
      final from = DateTime.utc(2026, 8, 1, 4, 50);
      final to = DateTime.utc(2026, 8, 1, 5, 0);
      mocked.adapter.onGet('$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey'
          '&detailFrom=${Uri.encodeComponent(from.toIso8601String())}'
          '&detailTo=${Uri.encodeComponent(to.toIso8601String())}', (server) {
        server.reply(200, {'days': []});
      });

      final detail = await _service(
        mocked.dio,
      ).fetchHrDetail(_dayKey, detailFrom: from, detailTo: to);

      expect(detail.days, isEmpty);
    });

    test('a local window is sent as UTC instants', () async {
      final mocked = _mockDio();
      final from = DateTime.utc(2026, 8, 1, 4, 50);
      final to = DateTime.utc(2026, 8, 1, 5, 0);
      mocked.adapter.onGet('$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey'
          '&detailFrom=${Uri.encodeComponent('2026-08-01T04:50:00.000Z')}'
          '&detailTo=${Uri.encodeComponent('2026-08-01T05:00:00.000Z')}', (
        server,
      ) {
        server.reply(200, {'days': []});
      });

      final detail = await _service(mocked.dio).fetchHrDetail(
        _dayKey,
        detailFrom: from.toLocal(),
        detailTo: to.toLocal(),
      );

      expect(detail.days, isEmpty);
    });

    test('a window with no points keeps null extremes', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [],
            'latest': null,
            'minuteSummary': null,
            'secondBySecond': {
              'from': '2026-08-01T04:50:00Z',
              'to': '2026-08-01T05:00:00Z',
              'maxBpm': null,
              'minBpm': null,
              'points': [],
            },
            'spotReadings': [],
          });
        },
      );

      final detail = await _service(mocked.dio).fetchHrDetail(_dayKey);

      expect(detail.latest, isNull);
      expect(detail.minuteSummary, isNull);
      expect(detail.secondBySecond?.points, isEmpty);
      expect(detail.secondBySecond?.maxBpm, isNull);
      expect(detail.secondBySecond?.minBpm, isNull);
      expect(detail.spotReadings, isEmpty);
    });

    test('a null spotReadings stays null, not an empty list', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {'days': [], 'spotReadings': null}),
      );

      final detail = await _service(mocked.dio).fetchHrDetail(_dayKey);

      expect(detail.spotReadings, isNull);
    });

    test(
      'release: a missing route throws and no demo heart rate is read',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(
          '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
          (server) => server.reply(404, null),
        );
        final service =
            MetricSeriesService(
                ApiConfig.parse(_baseUrl, _apiKey),
                dio: mocked.dio,
                signer: RequestSigner(
                  now: () => 1760000000,
                  nonce: () => '00112233445566778899aabbccddeeff',
                ),
              )
              ..demo = false
              ..fixturesAllowed = false
              ..fixtures = FixtureStore(bundle: _FailingBundle());

        await expectLater(
          service.fetchHrDetail(_dayKey),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test('a mismatched window is malformed', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': _dayKey,
                'startTime': '2026-08-01T00:00:00Z',
                'offsets': [0, 1],
                'values': [61],
              },
            ],
          });
        },
      );

      await expectLater(
        _service(mocked.dio).fetchHrDetail(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('year trend parses 52 newest-first weeks oldest first', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet('$_baseUrl/api/metrics/readiness/trend?range=year', (
        server,
      ) {
        server.reply(200, {
          'metricId': 'readiness',
          'range': 'year',
          'from': '2025-12-08',
          'to': '2026-11-30',
          'label': 'Last 12 months',
          'points': [
            for (var i = 0; i < 52; i++)
              {
                'weekStart': shiftDayKey('2026-11-30', -i * 7),
                'avg': i == 1
                    ? null
                    : i == 0
                    ? 66
                    : i == 2
                    ? 60
                    : 63,
                'daysWithData': i == 1 ? 0 : (i == 2 ? 5 : 7),
              },
          ],
          'counts': {'good': 28, 'fair': 19, 'low': 4},
        });
      });

      final trend = await _service(mocked.dio).fetchYearTrend('readiness');

      expect(trend.metricId, 'readiness');
      expect(trend.range, 'year');
      expect(trend.fromDayKey, '2025-12-08');
      expect(trend.toDayKey, '2026-11-30');
      expect(trend.label, 'Last 12 months');
      expect(trend.counts.good, 28);
      expect(trend.counts.fair, 19);
      expect(trend.counts.low, 4);
      expect(trend.points, hasLength(52));
      expect(trend.points.first.weekStart, '2025-12-08');
      expect(trend.points.first.avg, 63);
      expect(trend.points[49].weekStart, '2026-11-16');
      expect(trend.points[49].avg, 60);
      expect(trend.points[50].avg, isNull);
      expect(trend.points.last.weekStart, '2026-11-30');
      expect(trend.points.last.avg, 66);
      expect(trend.weeksWithData, 51);
      expect(trend.average, 63);
      expect(trend.minAverage, 60);
      expect(trend.maxAverage, 66);
    });

    test(
      'a year trend ends on the requested day when it is asked to',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(
          '$_baseUrl/api/metrics/readiness/trend?range=year&to=2025-12-07',
          (server) => server.reply(200, {
            'metricId': 'readiness',
            'range': 'year',
            'from': '2024-12-09',
            'to': '2025-12-07',
            'points': [
              {'weekStart': '2025-12-01', 'avg': 61, 'daysWithData': 7},
            ],
            'counts': {'good': 1, 'fair': 0, 'low': 0},
          }),
        );

        final trend = await _service(
          mocked.dio,
        ).fetchYearTrend('readiness', to: '2025-12-07');

        expect(trend.toDayKey, '2025-12-07');
        expect(trend.fromDayKey, '2024-12-09');
      },
    );

    test('a server that ignores the end is rejected, not shown as the '
        'year that was asked for', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year&to=2025-12-07',
        (server) => server.reply(200, {
          'metricId': 'readiness',
          'range': 'year',
          'from': '2025-12-08',
          'to': '2026-11-30',
          'points': <dynamic>[],
          'counts': {'good': 0, 'fair': 0, 'low': 0},
        }),
      );

      await expectLater(
        _service(mocked.dio).fetchYearTrend('readiness', to: '2025-12-07'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('a year trend 404 throws a not-found error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(mocked.dio).fetchYearTrend('readiness'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('a year trend server error throws', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/readiness/trend?range=year',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(mocked.dio).fetchYearTrend('readiness'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });

  group('compare', () {
    test(
      'asks for both metrics and the period, then parses the days',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(
          '$_baseUrl/api/compare?metrics=hrv%2CsleepScore&range=6m',
          (server) {
            server.reply(200, {
              'range': '6m',
              'metrics': ['hrv', 'sleepScore'],
              'sharedDays': 2,
              'movedTogetherDays': 1,
              'link': null,
              'series': [
                {'dayKey': '2026-11-29', 'a': 48, 'b': 79, 'state': 'together'},
                {'dayKey': '2026-11-30', 'a': 51, 'b': 74, 'state': null},
              ],
            });
          },
        );

        final compare = await _service(mocked.dio).fetchCompare(
          metricA: 'hrv',
          metricB: 'sleepScore',
          range: CompareRange.sixMonths,
        );

        expect(compare.range, '6m');
        expect(compare.metrics, ['hrv', 'sleepScore']);
        expect(compare.sharedDays, 2);
        expect(compare.movedTogetherDays, 1);
        expect(compare.length, 2);
        expect(compare.dayAt(0)?.state, CompareDayState.together);
        expect(compare.dayAt(1)?.state, isNull);
        expect(compare.dayAt(1)?.a, 51);
        expect(compare.link, isNull);
        expect(compare.movedTogetherShare, closeTo(0.5, 1e-9));
      },
    );

    test('a 404 throws a not-found error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/compare?metrics=hrv%2CsleepScore&range=month',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(mocked.dio).fetchCompare(
          metricA: 'hrv',
          metricB: 'sleepScore',
          range: CompareRange.month,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('a 404 for HRV and Recovery time throws a not-found error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/compare?metrics=hrv%2CrecoveryTime&range=month',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(mocked.dio).fetchCompare(
          metricA: 'hrv',
          metricB: 'recoveryTime',
          range: CompareRange.month,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('a compare server error throws', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        '$_baseUrl/api/compare?metrics=hrv%2CsleepScore&range=month',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(mocked.dio).fetchCompare(
          metricA: 'hrv',
          metricB: 'sleepScore',
          range: CompareRange.month,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });
}

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

MetricSeriesService _service(Dio dio) => MetricSeriesService(
  ApiConfig.parse(_baseUrl, _apiKey),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
);

class _FailingBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw StateError('read asset $key');
}
