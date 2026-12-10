import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _route = '$_baseUrl/api/daily-metrics?from=$_dayKey&to=$_dayKey';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('DailyMetricsService', () {
    test('parses a day with nulls preserved', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {
          'days': [
            {
              'dayKey': _dayKey,
              'steps': 4321,
              'avgHr': 61.4,
              'skinTempDeviationC': null,
              'spo2Samples': 12,
              'workoutCount': 1,
              'workoutCalories': 620,
              'dayCaloriesKcal': 2480,
              'readinessBand': 'good',
            },
          ],
        });
      });

      final days = await _service(
        mocked.dio,
      ).fetchRange(from: _dayKey, to: _dayKey);

      expect(days, hasLength(1));
      expect(days.single.dayKey, _dayKey);
      expect(days.single.steps, 4321);
      expect(days.single.avgHr, 61.4);
      expect(days.single.skinTempDeviationC, isNull);
      expect(days.single.spo2Samples, 12);
      expect(days.single.workoutCount, 1);
      expect(days.single.workoutCalories, 620);
      expect(days.single.dayCaloriesKcal, 2480);
      expect(days.single.readinessBand, isNotNull);
    });

    test('a missing day returns null', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'days': <dynamic>[]});
      });

      expect(await _service(mocked.dio).fetchDay(_dayKey), isNull);
    });

    test('a null days value is a malformed response', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'days': null});
      });

      await expectLater(
        _service(mocked.dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('HTTP 500 is a server error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(500, {
          'error': {'code': 'internal', 'message': 'boom'},
        });
      });

      await expectLater(
        _service(mocked.dio).fetchDay(_dayKey),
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

ApiConfigStorage _config() => ApiConfigStorage(
  _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
);

RequestSigner _fixedSigner() => RequestSigner(
  now: () => 1760000000,
  nonce: () => '00112233445566778899aabbccddeeff',
);

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

DailyMetricsService _service(Dio dio) =>
    DailyMetricsService(_config(), dio: dio, signer: _fixedSigner());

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
