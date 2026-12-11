import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('GoalsService', () {
    test('parses the served goals, ranges and suggestion', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/goals',
        (server) => server.reply(200, {
          'steps': 8000,
          'sleepMin': 480,
          'activeHours': 5,
          'workoutsPerWeek': 4,
          'activeKcal': 500,
          'limits': {
            'steps': {'min': 1000, 'max': 30000, 'step': 500},
            'sleepMin': {'min': 300, 'max': 720, 'step': 15},
            'activeHours': {'min': 1, 'max': 24, 'step': 1},
            'workoutsPerWeek': {'min': 1, 'max': 14, 'step': 1},
            'activeKcal': {'min': 100, 'max': 2000, 'step': 50},
          },
          'suggested': {
            'steps': 8200,
            'sleepMin': 480,
            'activeHours': 4,
            'workoutsPerWeek': 3,
            'activeKcal': 450,
          },
        }),
      );

      final goals = await _service(dio).fetch();

      expect(goals.steps, 8000);
      expect(goals.limit(GoalKind.steps).max, 30000);
      expect(goals.suggestion(GoalKind.workoutsPerWeek), 3);
      expect(goals.isSet, isTrue);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/goals', (server) => server.reply(404, null));

      final goals = await _service(dio).fetch();

      expect(goals.steps, 11000);
      expect(goals.sleepMin, 465);
      expect(goals.limit(GoalKind.steps).max, 50000);
      expect(goals.suggestion(GoalKind.activeKcal), 450);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/goals', (server) => server.reply(500, null));

      await expectLater(
        _service(dio).fetch(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('save sends every goal at once', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/goals',
        (server) => server.reply(200, {}),
        data: utf8.encode(
          jsonEncode({
            'steps': 12000,
            'sleepMin': 465,
            'activeHours': 10,
            'workoutsPerWeek': 4,
            'activeKcal': 400,
          }),
        ),
      );

      await _service(dio).save(
        const GoalTargets(
          steps: 12000,
          sleepMin: 465,
          activeHours: 10,
          workoutsPerWeek: 4,
          activeKcal: 400,
        ),
      );
    });

    test('a value outside its range reports the limit', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/goals',
        (server) => server.reply(422, {
          'error': {
            'code': 'goal_out_of_range',
            'message': 'Max 50,000 steps a day',
          },
        }),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).save(
          const GoalTargets(
            steps: 60000,
            sleepMin: 465,
            activeHours: 10,
            workoutsPerWeek: 4,
            activeKcal: 400,
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.clientError)
              .having((e) => e.code, 'code', 'goal_out_of_range')
              .having((e) => e.message, 'message', 'Max 50,000 steps a day'),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

GoalsService _service(Dio dio) => GoalsService(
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

const _assets = ['assets/fixtures/routes/goals.json'];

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
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
