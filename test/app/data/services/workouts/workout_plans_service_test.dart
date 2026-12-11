import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

const _plan = IntervalPlan(
  id: '',
  name: 'Track 400s',
  reps: 6,
  repDistanceM: 400,
  restSec: 90,
  sportId: 'run',
);

void main() {
  group('WorkoutPlansService', () {
    test('fetch parses the served plans', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/workout-plans', (server) {
        server.reply(200, {
          'plans': [
            {
              'id': 'pln_01',
              'name': 'Track 400s',
              'reps': 6,
              'repDistanceM': 400,
              'repSec': null,
              'restSec': 90,
              'sportId': 'run',
            },
            {
              'id': 'pln_02',
              'name': 'Tempo 30',
              'reps': 10,
              'repDistanceM': null,
              'repSec': 30,
              'restSec': 120,
              'sportId': 'run',
            },
          ],
        });
      });

      final plans = await _service(dio).fetch();

      expect(plans, hasLength(2));
      expect(plans.first.id, 'pln_01');
      expect(plans.first.name, 'Track 400s');
      expect(plans.first.reps, 6);
      expect(plans.first.repDistanceM, 400);
      expect(plans.first.repSec, isNull);
      expect(plans.first.restSec, 90);
      expect(plans.last.repDistanceM, isNull);
      expect(plans.last.repSec, 30);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/workout-plans',
        (server) => server.reply(404, null),
      );

      final plans = await _service(dio).fetch();

      expect(plans.map((plan) => plan.name), ['Tue intervals', 'Hill reps']);
      expect(plans.first.reps, 6);
      expect(plans.first.repDistanceM, 400);
      expect(plans.first.restSec, 90);
      expect(plans.first.sportId, 'run');
    });

    test('save returns the stored plan', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost('$_baseUrl/api/workout-plans', (server) {
        server.reply(201, {
          'id': 'pln_track_400s',
          'name': 'Track 400s',
          'reps': 6,
          'repDistanceM': 400,
          'repSec': null,
          'restSec': 90,
          'sportId': 'run',
        });
      }, data: Matchers.any);

      final saved = await _service(dio).save(_plan);

      expect(saved.id, 'pln_track_400s');
      expect(saved.name, 'Track 400s');
      expect(saved.reps, 6);
      expect(saved.repDistanceM, 400);
      expect(saved.restSec, 90);
      expect(saved.sportId, 'run');
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/workout-plans',
        (server) => server.reply(500, null),
      );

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

    test('a failed save reports the server error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/workout-plans',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).save(_plan),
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

WorkoutPlansService _service(Dio dio) => WorkoutPlansService(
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

const _assets = ['assets/fixtures/routes/workout-plans.json'];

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
