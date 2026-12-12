import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _clientId = 'w_01K';

final _started = DateTime.utc(2026, 12, 6, 17, 31);

WorkoutSession _session() => WorkoutSession(
  sportId: 'run',
  state: WorkoutSessionState.recording,
  startedAt: _started,
  distanceM: 1240,
  paceSecPerKm: 348,
  elapsedSec: 432,
  steps: 3020,
  gps: [
    WorkoutTrackPoint(
      at: DateTime.utc(2026, 12, 6, 17, 31, 5),
      lat: 12.9716,
      lng: 77.5946,
      accM: 6,
    ),
  ],
);

void main() {
  group('WorkoutSessionService', () {
    test('upsert returns the stored session', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/workouts/$_clientId',
        (server) => server.reply(200, {
          'id': 'act_01K',
          'sportId': 'run',
          'sportFamily': 'distance',
          'state': 'recording',
          'startedAt': '2026-12-06T17:31:00Z',
          'distanceM': 1240,
          'paceSecPerKm': 348,
          'elapsedSec': 432,
          'steps': 3020,
          'plan': {'sets': 3, 'reps': 10, 'restSec': 90},
          'events': [
            {
              'type': 'set',
              'n': 1,
              'reps': 10,
              'kg': 40,
              'durationSec': 48,
              'at': '2026-12-06T18:02:00Z',
            },
          ],
          'peakHrByRound': [
            {'round': 1, 'bpm': 162},
          ],
          'effort': 7,
          'laps': [
            {'n': 1, 'at': '2026-12-06T17:36:00Z', 'distanceM': 1000},
          ],
          'pauses': <Object>[],
          'gps': [
            {
              'ts': '2026-12-06T17:31:05Z',
              'lat': 12.9716,
              'lng': 77.5946,
              'accM': 6,
            },
          ],
        }),
        data: Matchers.any,
      );

      final stored = await _service(dio).upsert(_clientId, _session());

      expect(stored.id, 'act_01K');
      expect(stored.sportId, 'run');
      expect(stored.sportFamily, WorkoutSportFamily.distance);
      expect(stored.state, WorkoutSessionState.recording);
      expect(stored.startedAt, _started);
      expect(stored.distanceM, 1240);
      expect(stored.paceSecPerKm, 348);
      expect(stored.elapsedSec, 432);
      expect(stored.steps, 3020);
      expect(stored.plan?.sets, 3);
      expect(stored.plan?.reps, 10);
      expect(stored.plan?.restSec, 90);
      expect(stored.events.single.type, WorkoutEventType.set);
      expect(stored.events.single.reps, 10);
      expect(stored.events.single.kg, 40);
      expect(stored.events.single.durationSec, 48);
      expect(stored.events.single.at, DateTime.utc(2026, 12, 6, 18, 2));
      expect(stored.peakHrByRound.single.round, 1);
      expect(stored.peakHrByRound.single.bpm, 162);
      expect(stored.effort, 7);
      expect(stored.laps.single.n, 1);
      expect(stored.laps.single.distanceM, 1000);
      expect(stored.pauses, isEmpty);
      expect(stored.gps.single.accM, 6);
    });

    test('a 404 without a body throws notFound, never the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/workouts/$_clientId',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).upsert(_clientId, _session()),
        throwsA(
          isA<ApiException>().having((e) => e.type, 'type', ApiFailureType.notFound),
        ),
      );
    });

    test('demo returns the fixture session and sends no request', () async {
      final dio = _dio();
      var sent = 0;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent++;
            handler.next(options);
          },
        ),
      );
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/workouts/$_clientId',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );

      final stored = await _service(dio, demo: true).upsert(
        _clientId,
        _session(),
      );

      expect(sent, 0);
      expect(stored.id, 'act_01K');
      expect(stored.sportId, 'run');
      expect(stored.sportFamily, WorkoutSportFamily.distance);
      expect(stored.state, WorkoutSessionState.recording);
      expect(stored.distanceM, 1240);
      expect(stored.paceSecPerKm, 348);
      expect(stored.elapsedSec, 432);
      expect(stored.steps, 3020);
      expect(stored.plan?.sets, 3);
      expect(stored.events.single.type, WorkoutEventType.set);
      expect(stored.events.single.reps, 10);
      expect(stored.events.single.kg, 40);
      expect(stored.events.single.durationSec, 48);
      expect(stored.peakHrByRound.single.bpm, 162);
      expect(stored.effort, 7);
      expect(stored.laps.single.distanceM, 1000);
      expect(stored.gps.single.lat, 12.9716);
      expect(stored.gps.single.accM, 6);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/workouts/$_clientId',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).upsert(_clientId, _session()),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('a 404 with an error code is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/workouts/$_clientId',
        (server) => server.reply(404, {
          'error': {'code': 'unknown_workout', 'message': 'No such workout'},
        }),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).upsert(_clientId, _session()),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'unknown_workout'),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

WorkoutSessionService _service(Dio dio, {bool demo = false}) =>
    WorkoutSessionService(
      ApiConfigStorage(
        _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
      ),
      dio: dio,
      signer: RequestSigner(
        now: () => 1760000000,
        nonce: () => '00112233445566778899aabbccddeeff',
      ),
    )
      ..fixtures = _fixtures()
      ..fixturesAllowed = true
      ..demo = demo;

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/routes/workout-session.json'];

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
