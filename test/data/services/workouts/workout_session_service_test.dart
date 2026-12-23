import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';

import '../../../support/test_server.dart';

const _baseUrl = 'https://example.test';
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

    test('demo returns the sent session and sends no request', () async {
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
      expect(stored.id, isNull);
      expect(stored.sportId, 'run');
      expect(stored.state, WorkoutSessionState.recording);
      expect(stored.startedAt, _started);
      expect(stored.distanceM, 1240);
      expect(stored.paceSecPerKm, 348);
      expect(stored.elapsedSec, 432);
      expect(stored.steps, 3020);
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
      testServer(url: _baseUrl),
      dio: dio,
    )..demo = demo;

