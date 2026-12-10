import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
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
