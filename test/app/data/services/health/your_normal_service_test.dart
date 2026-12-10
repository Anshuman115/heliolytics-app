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
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('YourNormalService', () {
    test('parses the served bands', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/your-normal?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'baseline': {'nights': 9, 'of': 14},
            'signals': [
              {
                'id': 'hrv',
                'label': 'HRV',
                'today': 52,
                'low': 44,
                'high': 68,
              },
            ],
          });
        },
      );

      final normal = await _service(dio).fetchDay(_dayKey);

      expect(normal.baseline.nights, 9);
      expect(normal.baseline.isSettled, isFalse);
      expect(normal.signals, hasLength(1));
      expect(normal.signal('hrv')?.low, 44);
      expect(normal.signal('hrv')?.hasBand, isTrue);
      expect(normal.signal('temp'), isNull);
    });

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/your-normal?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      final normal = await _service(dio, fixtures: _fixtures()).fetchDay(
        _dayKey,
      );

      expect(normal.baseline.nights, 9);
      expect(normal.signals.map((s) => s.id), ['hrv', 'rhr', 'breath', 'temp']);
      expect(normal.signal('rhr')?.today, 61);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/your-normal?date=$_dayKey',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio, fixtures: _fixtures()).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('demo mode reads the demo file', () async {
      final service = _service(_dio(), fixtures: _fixtures())..demo = true;

      final normal = await service.fetchDay(todayDayKey());

      expect(normal.dayKey, todayDayKey());
      expect(normal.baseline.isSettled, isTrue);
      expect(normal.signals, hasLength(4));
      expect(normal.signal('hrv')?.today, 58);
      expect(normal.signal('temp')?.high, 0.4);
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

YourNormalService _service(Dio dio, {FixtureStore? fixtures}) =>
    YourNormalService(
      ApiConfigStorage(
        _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
      ),
      dio: dio,
      signer: RequestSigner(
        now: () => 1760000000,
        nonce: () => '00112233445566778899aabbccddeeff',
      ),
    )..fixtures = fixtures ?? _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = [
  'assets/fixtures/routes/your-normal.json',
  'assets/fixtures/demo/your-normal.json',
];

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
