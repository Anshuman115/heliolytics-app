import 'dart:io';

import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('RecoveryTimeService', () {
    test('parses the served recovery', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/recovery-time?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'hoursLeft': 3,
            'readyAt': '2026-12-06T21:00:00Z',
            'workoutId': 'act_01J',
            'windowHours': 18,
            'recovered': false,
          });
        },
      );

      final recovery = await _service(dio).fetchDay(_dayKey);

      expect(recovery.dayKey, _dayKey);
      expect(recovery.hoursLeft, 3);
      expect(recovery.readyAt, DateTime.utc(2026, 12, 6, 21));
      expect(recovery.workoutId, 'act_01J');
      expect(recovery.windowHours, 18);
      expect(recovery.recovered, isFalse);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/recovery-time?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      final recovery = await _service(dio).fetchDay(_dayKey);

      expect(recovery.hoursLeft, 11);
      expect(recovery.readyAt, DateTime.utc(2026, 12, 7, 5));
      expect(recovery.workoutId, 'act_01J');
      expect(recovery.windowHours, 22);
      expect(recovery.recovered, isFalse);
    });

    test('allowFixture false leaves a bare 404 unserved', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/recovery-time?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio).fetchDay(_dayKey, allowFixture: false),
        throwsA(
          isA<ApiException>().having(
            (error) => error.isUnservedRoute,
            'isUnservedRoute',
            isTrue,
          ),
        ),
      );
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/recovery-time?date=$_dayKey',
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
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

RecoveryTimeService _service(Dio dio) => RecoveryTimeService(
  ApiConfig.parse(_baseUrl, _apiKey),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/routes/recovery-time.json'];

