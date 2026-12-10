import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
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
          server.reply(500, {'error': {'code': 'boom'}});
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
      mocked.adapter.onGet(
        '$_baseUrl/api/metrics/hr?from=$_dayKey&to=$_dayKey'
        '&detailFrom=${Uri.encodeComponent(from.toIso8601String())}'
        '&detailTo=${Uri.encodeComponent(to.toIso8601String())}',
        (server) {
          server.reply(200, {'days': []});
        },
      );

      final detail = await _service(
        mocked.dio,
      ).fetchHrDetail(_dayKey, detailFrom: from, detailTo: to);

      expect(detail.days, isEmpty);
    });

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
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
);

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
