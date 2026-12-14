import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StepsService', () {
    test('parses the hours, the goal and the usual count by now', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/steps?date=$_dayKey', (server) {
        server.reply(200, {
          'dayKey': _dayKey,
          'hourly': [0, 0, 0, 0, 0, 0, 120, 640],
          'goal': 8000,
          'goalMetAt': '2026-12-06T13:02:00Z',
          'usualByNow': 6400,
          'totals30': [
            {'dayKey': '2026-12-05', 'steps': 7420, 'classification': 'low'},
          ],
          'asOfAt': '2026-12-06T13:10:00Z',
        });
      });

      final day = await _service(dio).fetchDay(_dayKey);

      expect(day.hourly, [0, 0, 0, 0, 0, 0, 120, 640]);
      expect(day.goal, 8000);
      expect(day.goalMetAt, DateTime.utc(2026, 12, 6, 13, 2));
      expect(day.usualByNow, 6400);
      expect(day.totals30.single.classification, StepsDayBand.low);
      expect(day.asOfAt, DateTime.utc(2026, 12, 6, 13, 10));
    });

    test(
      'a live day with no steps and no goal reads the served nulls',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          '$_baseUrl/api/steps?date=$_dayKey',
          (server) => server.reply(200, {
            'dayKey': _dayKey,
            'hourly': <int>[],
            'goal': null,
            'goalMetAt': null,
            'usualByNow': null,
            'totals30': <Object>[],
            'asOfAt': null,
          }),
        );

        final day = await _service(dio).fetchDay(_dayKey);

        expect(day.hourly, isEmpty);
        expect(day.goal, isNull);
        expect(day.goalMetAt, isNull);
        expect(day.usualByNow, isNull);
        expect(day.totals30, isEmpty);
        expect(day.asOfAt, isNull);
      },
    );

    test('a bad date keeps the server code and is not the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/steps?date=$_dayKey',
        (server) => server.reply(400, {
          'error': {'code': 'invalid_date', 'message': 'bad date'},
        }),
      );

      await expectLater(
        _service(dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 400)
              .having((e) => e.code, 'code', 'invalid_date'),
        ),
      );
    });

    test(
      'a dropped connection is thrown, not replaced by the fixture',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          '$_baseUrl/api/steps?date=$_dayKey',
          (server) => server.throws(
            0,
            DioException.connectionError(
              requestOptions: RequestOptions(path: '/api/steps'),
              reason: 'offline',
            ),
          ),
        );

        await expectLater(
          _service(dio).fetchDay(_dayKey),
          throwsA(isA<DioException>()),
        );
      },
    );

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/steps?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      final day = await _service(dio).fetchDay(_dayKey);

      expect(day.dayKey, '2026-12-06');
      expect(day.hourly, hasLength(24));
      expect(day.goal, 10000);
      expect(day.usualByNow, 6100);
      expect(day.totals30, hasLength(30));
      expect(day.asOfAt, DateTime.utc(2026, 12, 6, 9, 40));
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/steps?date=$_dayKey',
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

      expect(day.goal, 10000);
      expect(day.hourly, hasLength(24));
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

StepsService _service(Dio dio) => StepsService(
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

const _assets = ['assets/fixtures/routes/steps.json'];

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
