import 'dart:io';

import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/health/recovery_time_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';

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

    for (final status in [404, 405]) {
      test('a $status without a body is an error, not a fixture', () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          '$_baseUrl/api/recovery-time?date=$_dayKey',
          (server) => server.reply(status, null),
        );

        await expectLater(
          _service(dio).fetchDay(_dayKey),
          throwsA(
            isA<ApiException>().having(
              (e) => e.statusCode,
              'status',
              status,
            ),
          ),
        );
      });
    }

    test('demo mode reads the demo file', () async {
      final recovery = await (_service(_dio())..demo = true).fetchDay(_dayKey);

      expect(recovery.hoursLeft, 11);
      expect(recovery.readyAt, DateTime.utc(2026, 12, 7, 5));
      expect(recovery.workoutId, 'act_01J');
      expect(recovery.windowHours, 22);
      expect(recovery.recovered, isFalse);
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
  testServer(url: _baseUrl),
  dio: dio,
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/demo/recovery-time.json'];

