import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';

const _baseUrl = 'https://example.test';
const _weekStart = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('WeekSummaryService', () {
    test('parses the served week', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/week-summary?weekStart=$_weekStart',
        (server) {
          server.reply(200, {
            'weekStart': _weekStart,
            'days': [
              for (var i = 0; i < 7; i++)
                {
                  'dayKey': shiftDayKey(_weekStart, i),
                  'steps': i == 0 ? 8120 : 6400,
                  'goalMet': i == 0,
                  'activeMin': i == 0 ? 42 : 18,
                  'workouts': i == 0 ? 1 : 0,
                  'asleepAfter': i == 0 ? '23:05' : null,
                  'recorded': i < 2,
                },
            ],
            'lastWeek': {'steps': 60120, 'activeMin': 280, 'workouts': 4},
            'busiestDay': '2026-12-03',
          });
        },
      );

      final week = await _service(dio).fetchWeek(_weekStart);

      expect(week.weekStart, _weekStart);
      expect(week.days, hasLength(7));
      expect(week.days.first.dayKey, _weekStart);
      expect(week.days.first.steps, 8120);
      expect(week.days.first.goalMet, isTrue);
      expect(week.days.first.activeMin, 42);
      expect(week.days.first.workouts, 1);
      expect(week.days.first.asleepAfter, '23:05');
      expect(week.days.first.recorded, isTrue);
      expect(week.days.last.steps, 6400);
      expect(week.lastWeek?.steps, 60120);
      expect(week.busiestDay, '2026-12-03');
    });

    test('a 404 throws a not-found error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/week-summary?weekStart=$_weekStart',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio).fetchWeek(_weekStart),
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
        '$_baseUrl/api/week-summary?weekStart=$_weekStart',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetchWeek(_weekStart),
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

WeekSummaryService _service(Dio dio) => WeekSummaryService(
  ApiConfig.parse(_baseUrl, _apiKey),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(bundle: MemoryAssetBundle(const {}));
