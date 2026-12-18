import 'dart:convert';

import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _route = '$_baseUrl/api/activities?from=$_dayKey&to=$_dayKey';
const _rangeRoute = '$_baseUrl/api/activities?from=2026-07-03&to=2026-08-01';
const _detailPath = '/api/activities/act_01J';
const _detailRoute = '$_baseUrl$_detailPath';
const _detailFixtureAsset = 'assets/fixtures/routes/activities-id.json';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({
  Dio dio,
  DioAdapter adapter,
  List<RequestOptions> requests,
});

void main() {
  group('ActivitiesService', () {
    test('parses an activity with nullable fields and UTC times', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {
          'activities': [
            {
              'kind': 'workout',
              'dayKey': _dayKey,
              'startedAt': '2026-08-01T06:00:00Z',
              'endedAt': '2026-08-01T06:45:00Z',
              'durationSec': 2700,
              'sportType': 1,
              'sportName': 'Outdoor Run',
              'calories': null,
              'avgHr': 142,
              'maxHr': 171,
              'minHr': null,
              'steps': 5400,
              'hasDetail': true,
            },
          ],
        });
      });

      final activities = await _service(mocked.dio).fetchDay(_dayKey);

      expect(activities, hasLength(1));
      final activity = activities.single;
      expect(activity.kind, ActivityKind.workout);
      expect(activity.sportName, 'Outdoor Run');
      expect(activity.calories, isNull);
      expect(activity.minHr, isNull);
      expect(activity.avgHr, 142);
      expect(activity.endedAt, DateTime.utc(2026, 8, 1, 6, 45));
      expect(activity.endedAt.isUtc, isTrue);
    });

    test('an empty list stays empty', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'activities': <dynamic>[]});
      });

      expect(await _service(mocked.dio).fetchDay(_dayKey), isEmpty);
    });

    test('fetchRange sends its from and to keys', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_rangeRoute, (server) {
        server.reply(200, {
          'activities': [
            {
              'kind': 'workout',
              'dayKey': '2026-08-01',
              'startedAt': '2026-08-01T06:00:00Z',
              'endedAt': '2026-08-01T06:45:00Z',
              'durationSec': 2700,
              'sportType': 1,
              'sportName': 'Run',
              'hasDetail': true,
            },
          ],
        });
      });

      final activities = await _service(
        mocked.dio,
      ).fetchRange('2026-07-03', '2026-08-01');

      expect(activities, hasLength(1));
      expect(activities.single.sportName, 'Run');
    });

    test('fetchRange sends the sport filter when one is chosen', () async {
      final mocked = _mockDio();
      final requests = <RequestOptions>[];
      mocked.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.next(options);
          },
        ),
      );
      const route =
          '$_baseUrl/api/activities?from=2026-07-03&to=2026-08-01&sport=run&sportType=1';
      mocked.adapter.onGet(route, (server) {
        server.reply(200, {'activities': <dynamic>[]});
      });

      final activities = await _service(
        mocked.dio,
      ).fetchRange('2026-07-03', '2026-08-01', sport: 'run', sportType: 1);

      expect(activities, isEmpty);
      expect(requests.single.uri.queryParameters, {
        'from': '2026-07-03',
        'to': '2026-08-01',
        'sport': 'run',
        'sportType': '1',
      });
    });

    test('a null activities value is a malformed response', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'activities': null});
      });

      await expectLater(
        _service(mocked.dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });

    test('HTTP 500 is a server error', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(500, {
          'error': {'code': 'internal', 'message': 'boom'},
        });
      });

      await expectLater(
        _service(mocked.dio).fetchDay(_dayKey),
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

  group('ActivitiesService detail', () {
    test('parses a workout with its zones', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(200, _detailJson);
      });

      final detail = await _service(mocked.dio).fetchDetail('act_01J');

      expect(detail.id, 'act_01J');
      expect(detail.kind, ActivityKind.workout);
      expect(detail.title, 'Outdoor Running');
      expect(detail.avgHr, 148);
      expect(detail.maxHr, 176);
      expect(detail.minHr, 98);
      expect(detail.durationSec, 2538);
      expect(detail.hasDetail, isTrue);
      expect(detail.zones, hasLength(6));
      expect(detail.zones.first.sec, 60);
      expect(detail.endedAt, DateTime.utc(2026, 12, 6, 2, 22, 18));
    });

    test('404 without an error body returns the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(404, null);
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: MemoryAssetBundle({_detailFixtureAsset: jsonEncode(_detailJson)}),
        );

      final detail = await service.fetchDetail('act_01J');

      expect(detail.title, 'Outdoor Running');
      expect(detail.zones, hasLength(6));
    });

    test('404 with an error body throws', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(404, {
          'error': {'code': 'workout_not_found', 'message': 'no such workout'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: MemoryAssetBundle({_detailFixtureAsset: jsonEncode(_detailJson)}),
        );

      await expectLater(
        service.fetchDetail('act_01J'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test(
      'strength sets and HIIT rounds parse with their server fields',
      () async {
        final mocked = _mockDio();
        mocked.adapter.onGet(_detailRoute, (server) {
          server.reply(200, {
            ..._detailJson,
            'durationSec': 3124,
            'sportName': 'Strength',
            'avgHr': 121,
            'maxHr': 158,
            'calories': 286,
            'trainingEffect': 2.6,
            'recoveryHours': 12,
            'steps': 1940,
            'trainingLoad': 65,
            'loadUsual': 74,
            'sets': [
              {
                'n': 1,
                'reps': 8,
                'kg': 60,
                'exercise': 'Squat',
                'at': '2026-12-06T01:50:00Z',
              },
              {
                'n': 2,
                'reps': 8,
                'kg': 45,
                'exercise': 'Bench press',
                'at': '2026-12-06T01:58:00Z',
              },
              {
                'n': 3,
                'reps': 10,
                'kg': 40,
                'exercise': 'Row',
                'at': '2026-12-06T02:02:00Z',
              },
              {
                'n': 9,
                'reps': 8,
                'kg': 40,
                'exercise': 'Row',
                'done': false,
                'at': '2026-12-06T02:09:00Z',
              },
            ],
            'avgRestSec': 72,
          });
        });

        final detail = await _service(mocked.dio).fetchDetail('act_01J');

        expect(detail.steps, 1940);
        expect(detail.loadUsual, 74);
        expect(detail.sets, hasLength(4));
        expect(detail.sets!.first.exercise, 'Squat');
        expect(detail.sets!.last.kg, 40);
        expect(detail.sets!.last.done, isFalse);
        expect(detail.sets!.first.done, isNull);
        expect(detail.avgRestDropBpm, isNull);
        expect(detail.avgRestSec, 72);
        expect(detail.compareToLast, isNull);
        expect(detail.hrDropBpm, isNull);
      },
    );

    test('HIIT rounds and the mind breathing read parse', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(200, {
          ..._detailJson,
          'sportName': 'HIIT',
          'durationSec': 1440,
          'avgHr': 163,
          'maxHr': 181,
          'steps': null,
          'trainingLoad': 122,
          'loadUsual': 74,
          'workSec': 40,
          'restSec': 20,
          'avgRestDropBpm': 14,
          'rounds': [
            {'round': 1, 'bpm': 158},
            {'round': 6, 'bpm': 181},
            {'round': 8, 'bpm': 176},
          ],
        });
      });

      final hiit = await _service(mocked.dio).fetchDetail('act_01J');
      expect(hiit.workSec, 40);
      expect(hiit.restSec, 20);
      expect(hiit.avgRestDropBpm, 14);
      expect(hiit.rounds, hasLength(3));
      expect(hiit.rounds!.last.bpm, 176);

      final mockedMind = _mockDio();
      mockedMind.adapter.onGet(_detailRoute, (server) {
        server.reply(200, {
          ..._detailJson,
          'sportName': 'Meditation',
          'durationSec': 900,
          'avgHr': 68,
          'minHr': 59,
          'calories': 21,
          'breathRpm': 11,
          'mindfulWeek': {'done': 3, 'total': 4},
        });
      });

      final mind = await _service(mockedMind.dio).fetchDetail('act_01J');
      expect(mind.breathRpm, 11);
      expect(mind.mindfulWeek?.done, 3);
      expect(mind.mindfulWeek?.total, 4);
    });

    test('the run summary fields parse from the server example', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(200, {
          ..._detailJson,
          'distanceM': 6000,
          'steps': 6120,
          'loadUsual': 74,
          'hrDropBpm': 24,
          'compareToLast': {
            'id': 'act_00Z',
            'distanceM': 5000,
            'paceDeltaSec': -8,
          },
          'vo2Max': 46,
          'elevationGainM': 42,
          'splits': [
            {'km': 1, 'sec': 440},
          ],
        });
      });

      final detail = await _service(mocked.dio).fetchDetail('act_01J');

      expect(detail.steps, 6120);
      expect(detail.loadUsual, 74);
      expect(detail.hrDropBpm, 24);
      expect(detail.vo2Max, 46);
      expect(detail.elevationGainM, 42);
      expect(detail.compareToLast?.id, 'act_00Z');
      expect(detail.compareToLast?.distanceM, 5000);
      expect(detail.compareToLast?.paceDeltaSec, -8);
      expect(detail.splits!.single.sec, 440);
      // The absent optional fields stay null.
      expect(detail.workSec, isNull);
      expect(detail.breathRpm, isNull);
    });

    test('a detail failure stays an error and does not fall back', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(500, {
          'error': {'code': 'internal', 'message': 'boom'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: MemoryAssetBundle({_detailFixtureAsset: jsonEncode(_detailJson)}),
        );

      await expectLater(
        service.fetchDetail('act_01J'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('a zones value that is not a list is malformed', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_detailRoute, (server) {
        server.reply(200, {..._detailJson, 'zones': 'none'});
      });

      await expectLater(
        _service(mocked.dio).fetchDetail('act_01J'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.malformedResponse,
          ),
        ),
      );
    });
  });

  group('ActivitiesService edits', () {
    const activitiesRoute = '$_baseUrl/api/activities';
    const suggestionsRoute = '$_baseUrl/api/workout-suggestions';

    Map<String, dynamic> sentBody(_MockedDio mocked) =>
        jsonDecode(utf8.decode(mocked.requests.single.data! as List<int>))
            as Map<String, dynamic>;

    test('trims a workout with PATCH and UTC times', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(
        _detailRoute,
        (server) => server.reply(200, {
          'id': 'act_01J',
          'start': '2026-11-30T01:42:00Z',
          'end': '2026-11-30T02:20:04Z',
          'edited': true,
          'rawStart': '2026-11-30T01:40:00Z',
          'rawEnd': '2026-11-30T02:22:18Z',
        }),
      );

      await _service(mocked.dio).updateActivityTimes(
        'act_01J',
        start: DateTime.utc(2026, 11, 30, 1, 42),
        end: DateTime.utc(2026, 11, 30, 2, 20, 4),
      );

      expect(mocked.requests.single.method, 'PATCH');
      expect(mocked.requests.single.uri.path, _detailPath);
      expect(sentBody(mocked), {
        'start': '2026-11-30T01:42:00.000Z',
        'end': '2026-11-30T02:20:04.000Z',
      });
    });

    test('a rejected trim throws the server message', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(_detailRoute, (server) {
        server.reply(422, {
          'error': {
            'code': 'invalid_workout_times',
            'message': 'End is before start',
          },
        });
      });

      await expectLater(
        _service(mocked.dio).updateActivityTimes(
          'act_01J',
          start: DateTime.utc(2026, 11, 30, 2, 20),
          end: DateTime.utc(2026, 11, 30, 1, 42),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.clientError)
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.code, 'code', 'invalid_workout_times')
              .having((e) => e.message, 'message', 'End is before start'),
        ),
      );
    });

    test('adds a workout with POST and its day, times and sport', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        activitiesRoute,
        (server) => server.reply(201, {'id': 'act_02K'}),
      );

      await _service(mocked.dio).createActivity(
        dayKey: '2026-11-30',
        start: DateTime.utc(2026, 11, 30, 7, 10),
        end: DateTime.utc(2026, 11, 30, 7, 44),
        sportId: 'run',
      );

      expect(mocked.requests.single.method, 'POST');
      expect(mocked.requests.single.uri.path, '/api/activities');
      expect(sentBody(mocked), {
        'dayKey': '2026-11-30',
        'start': '2026-11-30T07:10:00.000Z',
        'end': '2026-11-30T07:44:00.000Z',
        'sportId': 'run',
      });
    });

    test('deletes a workout without a body', () async {
      final mocked = _mockDio();
      mocked.adapter.onDelete(
        _detailRoute,
        (server) => server.reply(204, null),
      );

      await _service(mocked.dio).deleteActivity('act_01J');

      expect(mocked.requests.single.method, 'DELETE');
      expect(mocked.requests.single.uri.path, _detailPath);
      expect(mocked.requests.single.data, isNull);
    });

    test('a failed delete throws the server message', () async {
      final mocked = _mockDio();
      mocked.adapter.onDelete(_detailRoute, (server) {
        server.reply(500, {
          'error': {'code': 'delete_failed', 'message': 'Nothing changed'},
        });
      });

      await expectLater(
        _service(mocked.dio).deleteActivity('act_01J'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.serverError)
              .having((e) => e.message, 'message', 'Nothing changed'),
        ),
      );
    });

    test('restores a deleted workout', () async {
      final mocked = _mockDio();
      final route = '$_detailRoute/restore';
      mocked.adapter.onPost(route, (server) => server.reply(200, {}));

      await _service(mocked.dio).restoreActivity('act_01J');

      expect(mocked.requests.single.method, 'POST');
      expect(mocked.requests.single.uri.path, '$_detailPath/restore');
      expect(mocked.requests.single.data, isNull);
    });

    test('keeps a suggested workout', () async {
      final mocked = _mockDio();
      final route = '$_detailRoute/keep';
      mocked.adapter.onPost(route, (server) => server.reply(200, {}));

      await _service(mocked.dio).keepActivity('act_01J');

      expect(mocked.requests.single.method, 'POST');
      expect(mocked.requests.single.uri.path, '$_detailPath/keep');
    });

    test('reads suggestions and skips malformed entries', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(suggestionsRoute, (server) {
        server.reply(200, {
          'suggestions': [
            {
              'id': 'sug_01K',
              'dayKey': '2026-11-30',
              'start': '2026-11-30T01:40:00Z',
              'end': '2026-11-30T02:22:18Z',
              'sportId': 'run',
              'state': 'suggested',
            },
            {'id': 'sug_empty'},
            {'id': '', 'start': '2026-11-30T01:40:00Z', 'end': '2026-12-01T02:22:18Z'},
            {'id': 'sug_flipped', 'start': '2026-11-30T02:22:18Z', 'end': '2026-11-30T01:40:00Z'},
            {
              'id': 'sug_02L',
              'start': '2026-11-29T08:40:00Z',
              'end': '2026-11-29T09:22:00Z',
              'sportName': 'Running',
            },
            42,
          ],
        });
      });

      final suggestions = await _service(
        mocked.dio,
      ).fetchSuggestions();

      expect(suggestions, hasLength(2));
      expect(suggestions.first.id, 'sug_01K');
      expect(suggestions.first.start, DateTime.utc(2026, 11, 30, 1, 40));
      expect(suggestions.first.end, DateTime.utc(2026, 11, 30, 2, 22, 18));
      expect(suggestions.first.durationSec, 2538);
      expect(suggestions.first.sportId, 'run');
      expect(suggestions.first.sportName, isNull);
      expect(suggestions.last.id, 'sug_02L');
      expect(suggestions.last.sportId, isNull);
      expect(suggestions.last.sportName, 'Running');
    });

    test('a suggestions answer without a list is empty', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(suggestionsRoute, (server) {
        server.reply(200, {'suggestions': null});
      });

      expect(await _service(mocked.dio).fetchSuggestions(), isEmpty);
    });

    test('dismisses a suggested workout', () async {
      final mocked = _mockDio();
      final route = '$suggestionsRoute/sug_01K/dismiss';
      mocked.adapter.onPost(route, (server) => server.reply(200, {}));

      await _service(mocked.dio).dismissSuggestion('sug_01K');

      expect(mocked.requests.single.method, 'POST');
      expect(
        mocked.requests.single.uri.path,
        '/api/workout-suggestions/sug_01K/dismiss',
      );
    });

    test('a marked day reaches the change stream', () async {
      final service = _service(_mockDio().dio);
      final first = service.changes.first;

      service.markChanged('2026-11-30');

      expect(await first, '2026-11-30');
    });
  });
}

const Map<String, dynamic> _detailJson = {
  'id': 'act_01J',
  'kind': 'workout',
  'sportType': 1,
  'sportName': 'Outdoor Running',
  'dayKey': _dayKey,
  'startedAt': '2026-12-06T01:40:00Z',
  'endedAt': '2026-12-06T02:22:18Z',
  'durationSec': 2538,
  'avgHr': 148,
  'maxHr': 176,
  'minHr': 98,
  'calories': 412,
  'hasDetail': true,
  'zones': [
    {'zone': 0, 'sec': 60},
    {'zone': 1, 'sec': 200},
    {'zone': 2, 'sec': 540},
    {'zone': 3, 'sec': 960},
    {'zone': 4, 'sec': 600},
    {'zone': 5, 'sec': 180},
  ],
};

ApiConfig _config() => ApiConfig.parse(_baseUrl, _apiKey);

RequestSigner _fixedSigner() => RequestSigner(
  now: () => 1760000000,
  nonce: () => '00112233445566778899aabbccddeeff',
);

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  final requests = <RequestOptions>[];
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        handler.next(options);
      },
    ),
  );
  return (dio: dio, adapter: adapter, requests: requests);
}

ActivitiesService _service(Dio dio) =>
    ActivitiesService(_config(), dio: dio, signer: _fixedSigner());
