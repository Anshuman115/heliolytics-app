import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('EnergyService', () {
    test('parses the served battery and its curve', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/energy?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'now': 71,
            'recharged': 54,
            'drained': 26,
            'series': [
              {
                'ts': '2026-12-05T18:30:00Z',
                'value': 46,
              },
              {
                'ts': '2026-12-06T00:45:00Z',
                'value': 88,
              },
            ],
            'rechargeSplit': {'sleep': 48, 'calmRest': 6},
            'firstNight': false,
          });
        },
      );

      final day = await _service(dio).fetchDay(_dayKey);

      expect(day.now, 71);
      expect(day.series, hasLength(2));
      expect(day.series.last.value, 88);
      expect(day.rechargeSplit?.calmRest, 6);
      expect(day.drainSplit, isNull);
    });

    test('a first night parses with no battery', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/energy?date=$_dayKey',
        (server) => server.reply(200, {'dayKey': _dayKey, 'firstNight': true}),
      );

      final day = await _service(dio).fetchDay(_dayKey);

      expect(day.firstNight, isTrue);
      expect(day.now, isNull);
      expect(day.series, isEmpty);
    });

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/energy?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      final day = await _service(dio).fetchDay(_dayKey);

      expect(day.dayKey, '2026-12-06');
      expect(day.now, 62);
      expect(day.wakingToday, 88);
      expect(day.series, hasLength(288));
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/energy?date=$_dayKey',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('demo mode reads the route fixture while none is bundled', () async {
      final service = _service(_dio())..demo = true;

      final day = await service.fetchDay(todayDayKey());

      expect(day.now, 62);
      expect(day.firstNight, isFalse);
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

EnergyService _service(Dio dio) => EnergyService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/routes/energy.json'];

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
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
