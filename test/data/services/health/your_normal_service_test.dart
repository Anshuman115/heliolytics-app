import 'dart:io';

import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';

void main() {
  group('YourNormalService', () {
    test('parses the served bands', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/your-normal?date=$_dayKey', (
        server,
      ) {
        server.reply(200, {
          'dayKey': _dayKey,
          'baseline': {'nights': 9, 'of': 14},
          'signals': [
            {'id': 'hrv', 'label': 'HRV', 'today': 52, 'low': 44, 'high': 68},
          ],
        });
      });

      final normal = await _service(dio).fetchDay(_dayKey);

      expect(normal.baseline.nights, 9);
      expect(normal.baseline.isSettled, isFalse);
      expect(normal.signals, hasLength(1));
      expect(normal.signal('hrv')?.low, 44);
      expect(normal.signal('hrv')?.hasBand, isTrue);
      expect(normal.signal('temp'), isNull);
    });

    test('a 404 throws a not-found error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/your-normal?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio, fixtures: _fixtures()).fetchDay(_dayKey),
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
      testServer(url: _baseUrl),
      dio: dio,
    )..fixtures = fixtures ?? _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/demo/your-normal.json'];
