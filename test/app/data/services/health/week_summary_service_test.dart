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
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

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
              {
                'dayKey': '2026-11-30',
                'steps': 8120,
                'goalMet': true,
                'activeMin': 42,
                'workouts': 1,
                'asleepAfter': '23:05',
                'recorded': true,
              },
            ],
            'lastWeek': {'steps': 60120, 'activeMin': 280, 'workouts': 4},
            'busiestDay': '2026-12-03',
          });
        },
      );

      final week = await _service(dio).fetchWeek(_weekStart);

      expect(week.weekStart, _weekStart);
      expect(week.days, hasLength(1));
      expect(week.days.single.steps, 8120);
      expect(week.days.single.goalMet, isTrue);
      expect(week.days.single.activeMin, 42);
      expect(week.days.single.workouts, 1);
      expect(week.days.single.asleepAfter, '23:05');
      expect(week.days.single.recorded, isTrue);
      expect(week.lastWeek?.steps, 60120);
      expect(week.busiestDay, '2026-12-03');
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/week-summary?weekStart=$_weekStart',
        (server) => server.reply(404, null),
      );

      final week = await _service(dio).fetchWeek(_weekStart);

      expect(week.weekStart, _weekStart);
      expect(week.days, hasLength(2));
      expect(week.days.first.dayKey, '2026-11-30');
      expect(week.days.last.steps, 6400);
      expect(week.lastWeek?.activeMin, 280);
      expect(week.busiestDay, '2026-12-03');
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

const _assets = ['assets/fixtures/routes/week-summary.json'];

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
