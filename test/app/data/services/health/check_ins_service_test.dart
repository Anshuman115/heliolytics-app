import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('CheckInsService', () {
    test('parses the served answer', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/check-ins?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'score': 3,
            'answeredAt': '2026-12-06T06:58:00Z',
          });
        },
      );

      final checkIn = await _service(dio).fetchDay(_dayKey);

      expect(checkIn.dayKey, _dayKey);
      expect(checkIn.score, 3);
      expect(checkIn.answeredAt, DateTime.utc(2026, 12, 6, 6, 58));
      expect(checkIn.isScored, isTrue);
    });

    test('a day with no answer parses as unscored', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/check-ins?date=$_dayKey',
        (server) => server.reply(200, {'dayKey': _dayKey}),
      );

      final checkIn = await _service(dio).fetchDay(_dayKey);

      expect(checkIn.dayKey, _dayKey);
      expect(checkIn.score, isNull);
      expect(checkIn.answeredAt, isNull);
      expect(checkIn.isScored, isFalse);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/check-ins?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      final checkIn = await _service(dio).fetchDay(_dayKey);

      expect(checkIn.score, 4);
      expect(checkIn.answeredAt, DateTime.utc(2026, 12, 6, 6, 58));
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/check-ins?date=$_dayKey',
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

    test('save sends the score for the day', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/check-ins/$_dayKey',
        (server) => server.reply(200, {'dayKey': _dayKey}),
        data: utf8.encode(jsonEncode({'score': 5})),
      );

      await _service(dio).save(_dayKey, 5);
    });

    test('a failed save reports the server error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/check-ins/$_dayKey',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).save(_dayKey, 5),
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

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

CheckInsService _service(Dio dio) => CheckInsService(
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

const _assets = ['assets/fixtures/routes/check-ins.json'];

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
