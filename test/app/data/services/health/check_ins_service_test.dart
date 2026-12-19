import 'dart:convert';
import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('CheckInsService', () {
    test('parses the served answer', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/check-ins?date=$_dayKey', (
        server,
      ) {
        server.reply(200, {
          'dayKey': _dayKey,
          'score': 3,
          'answeredAt': '2026-12-06T06:58:00Z',
        });
      });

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

    test('a 404 throws a not-found error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/check-ins?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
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

    test('an accepted save reports the day it changed', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/check-ins/$_dayKey',
        (server) => server.reply(200, {'dayKey': _dayKey}),
        data: utf8.encode(jsonEncode({'score': 5})),
      );
      final service = _service(dio);
      final changed = <String>[];
      final subscription = service.changes.listen(changed.add);
      addTearDown(subscription.cancel);

      await service.save(_dayKey, 5);
      await Future<void>.delayed(Duration.zero);

      expect(changed, [_dayKey]);
    });

    test('a failed save reports no change', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/check-ins/$_dayKey',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );
      final service = _service(dio);
      final changed = <String>[];
      final subscription = service.changes.listen(changed.add);
      addTearDown(subscription.cancel);

      await expectLater(service.save(_dayKey, 5), throwsA(isA<ApiException>()));
      await Future<void>.delayed(Duration.zero);

      expect(changed, isEmpty);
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
  ApiConfig.parse(_baseUrl, _apiKey),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(bundle: MemoryAssetBundle(const {}));
