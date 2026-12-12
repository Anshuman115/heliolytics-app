import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _route = '$_baseUrl/api/sleep?from=$_dayKey&to=$_dayKey';
const _planRoute = '$_baseUrl/api/sleep-plan';
const _sessionRoute = '$_baseUrl/api/sleep/slp_01J';
const _scoreRoute = '$_baseUrl/api/sleep/2026-12-06/score';
const _restoreRoute = '$_baseUrl/api/sleep/slp_01J/restore';
const _deletedRoute = '$_baseUrl/api/sleep/deleted';
const _summaryRoute = '$_baseUrl/api/morning-summary?date=$_dayKey';
const _vitalsRoute = '$_baseUrl/api/nights/$_dayKey/vitals';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({
  Dio dio,
  DioAdapter adapter,
  List<RequestOptions> requests,
});

void main() {
  group('SleepService', () {
    test('parses a day with a null nap score and UTC times', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {
          'days': [
            {
              'dayKey': _dayKey,
              'main': {
                'startedAt': '2026-07-31T21:00:00Z',
                'endedAt': '2026-08-01T05:10:00Z',
                'score': 82,
                'totalMins': 430,
                'deepMins': 80,
                'remMins': 90,
                'lightMins': 230,
                'wakeMins': 30,
                'stagesTruncated': false,
                'wakes': 3,
                'stages': [
                  {
                    'start': '2026-07-31T21:00:00Z',
                    'end': '2026-07-31T21:05:00Z',
                    'type': 5,
                  },
                ],
              },
              'naps': [
                {
                  'startedAt': '2026-08-01T12:00:00Z',
                  'endedAt': '2026-08-01T12:40:00Z',
                  'score': null,
                  'totalMins': 40,
                  'deepMins': 0,
                  'remMins': 10,
                  'lightMins': 30,
                  'wakeMins': 0,
                  'stagesTruncated': false,
                  'stages': <dynamic>[],
                },
              ],
            },
          ],
        });
      });

      final day = await _service(mocked.dio).fetchDay(_dayKey);

      expect(day, isNotNull);
      expect(day!.dayKey, _dayKey);
      expect(day.main!.totalMins, 430);
      expect(day.main!.stages.single.type, 5);
      expect(day.main!.startedAt, DateTime.utc(2026, 7, 31, 21));
      expect(day.main!.startedAt.isUtc, isTrue);
      expect(day.main!.wakes, 3);
      expect(day.naps.single.score, isNull);
      expect(day.naps.single.wakes, isNull);
    });

    test('a missing day returns null', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'days': <dynamic>[]});
      });

      expect(await _service(mocked.dio).fetchDay(_dayKey), isNull);
    });

    test('a null days value is a malformed response', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'days': null});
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

    test('parses the served sleep plan', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_planRoute, (server) {
        server.reply(200, {
          'sleepNeedMin': 480,
          'wakeWeekday': '06:30',
          'wakeWeekend': '07:30',
          'daysMask': '1111111',
          'windDownLeadMin': 35,
          'bedtime': '22:45',
          'nightsWorn': {'n': 9, 'of': 14},
          'nights': [
            {'dayKey': '2026-12-02', 'result': 'hit'},
            {'dayKey': '2026-12-03', 'result': 'miss'},
          ],
          'updatedAt': '2026-12-05T21:10:00Z',
        });
      });

      final plan = await _service(mocked.dio).fetchPlan();

      expect(plan.sleepNeedMin, 480);
      expect(plan.bedtime, '22:45');
      expect(plan.windDownTime, '22:10');
      expect(plan.nightsWorn!.isLearning, isTrue);
      expect(
        plan.nights!.map((night) => night.result),
        ['hit', 'miss'],
      );
      expect(plan.updatedAt, DateTime.utc(2026, 12, 5, 21, 10));
    });

    test('a plan 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_planRoute, (server) => server.reply(404, null));

      final plan = await _service(mocked.dio).fetchPlan();

      expect(plan.bedtime, '22:30');
      expect(plan.windDownLeadMin, 45);
      expect(plan.windDownTime, '21:45');
      expect(plan.wakeWeekend, '07:30');
    });

    test('a plan server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        _planRoute,
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(mocked.dio).fetchPlan(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('saves the wake times and returns the stored plan', () async {
      final mocked = _mockDio();
      mocked.adapter.onPut(
        _planRoute,
        (server) => server.reply(200, {
          'sleepNeedMin': 480,
          'wakeWeekday': '06:45',
          'wakeWeekend': '08:00',
          'daysMask': '1111100',
          'windDownLeadMin': 45,
          'bedtime': '23:00',
          'updatedAt': '2026-12-05T21:10:00Z',
        }),
        data: {
          'wakeWeekday': '06:45',
          'wakeWeekend': '08:00',
          'daysMask': '1111100',
        },
      );

      final plan = await _service(mocked.dio).savePlan(
        const SleepPlanUpdate(
          wakeWeekday: '06:45',
          wakeWeekend: '08:00',
          daysMask: '1111100',
        ),
      );

      expect(plan.bedtime, '23:00');
      expect(plan.wakeWeekday, '06:45');
    });

    test('a plan write sends a changed wind down lead', () async {
      final mocked = _mockDio();
      mocked.adapter.onPut(
        _planRoute,
        (server) => server.reply(200, {
          'wakeWeekday': '06:45',
          'wakeWeekend': '08:00',
          'daysMask': '1111100',
          'windDownLeadMin': 30,
          'bedtime': '23:00',
        }),
        data: {
          'wakeWeekday': '06:45',
          'wakeWeekend': '08:00',
          'daysMask': '1111100',
          'windDownLeadMin': 30,
        },
      );

      final plan = await _service(mocked.dio).savePlan(
        const SleepPlanUpdate(
          wakeWeekday: '06:45',
          wakeWeekend: '08:00',
          daysMask: '1111100',
          windDownLeadMin: 30,
        ),
      );

      expect(plan.windDownTime, '22:30');
    });

    test('a plan validation failure throws the server code', () async {
      final mocked = _mockDio();
      mocked.adapter.onPut(
        _planRoute,
        (server) => server.reply(422, {
          'error': {
            'code': 'invalid_sleep_plan',
            'message': 'Wake time must be a local clock time',
          },
        }),
      );

      await expectLater(
        _service(mocked.dio).savePlan(
          const SleepPlanUpdate(
            wakeWeekday: '25:99',
            wakeWeekend: '08:00',
            daysMask: '1111100',
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.clientError)
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.code, 'code', 'invalid_sleep_plan')
              .having(
                (e) => e.message,
                'message',
                'Wake time must be a local clock time',
              ),
        ),
      );
    });

    test('a plan write 404 is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPut(
        _planRoute,
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(mocked.dio).savePlan(
          const SleepPlanUpdate(
            wakeWeekday: '06:45',
            wakeWeekend: '08:00',
            daysMask: '1111100',
          ),
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('parses one session with its original times and stages', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_sessionRoute, (server) {
        server.reply(200, {
          'id': 'slp_01J',
          'dayKey': '2026-12-05',
          'nap': true,
          'start': '2026-12-05T08:40:00Z',
          'end': '2026-12-05T09:22:00Z',
          'originalStart': '2026-12-05T08:38:00Z',
          'originalEnd': '2026-12-05T09:25:00Z',
          'edited': true,
          'score': 74,
          'efficiencyPct': 91,
          'stageMin': {'deep': 12, 'rem': 9, 'light': 18, 'wake': 3},
        });
      });

      final times = await _service(mocked.dio).fetchTimes('slp_01J');

      expect(times.id, 'slp_01J');
      expect(times.dayKey, '2026-12-05');
      expect(times.nap, isTrue);
      expect(times.edited, isTrue);
      expect(times.start, DateTime.utc(2026, 12, 5, 8, 40));
      expect(times.start!.isUtc, isTrue);
      expect(times.originalEnd, DateTime.utc(2026, 12, 5, 9, 25));
      expect(times.durationMin, 42);
      expect(times.stageMin!.rem, 9);
    });

    test('a session 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_sessionRoute, (server) => server.reply(404, null));

      final times = await _service(mocked.dio).fetchTimes('slp_01J');

      expect(times.id, 'slp_01J');
      expect(times.nap, isFalse);
      expect(times.edited, isFalse);
      expect(times.durationMin, 457);
      expect(times.originalStart, DateTime.utc(2026, 12, 5, 17, 28));
      expect(times.stageMin!.deep, 92);
    });

    test('an id with reserved punctuation stays one path segment', () async {
      final mocked = _mockDio();
      const id = 'a/b?c#d%';
      final encoded = Uri.encodeComponent(id);
      mocked.adapter.onGet('$_baseUrl/api/sleep/$encoded', (server) {
        server.reply(200, {
          'id': id,
          'dayKey': '2026-12-05',
          'nap': false,
          'start': '2026-12-05T17:28:00Z',
          'end': '2026-12-06T01:14:00Z',
          'originalStart': '2026-12-05T17:28:00Z',
          'originalEnd': '2026-12-06T01:14:00Z',
          'edited': false,
          'score': 80,
          'efficiencyPct': 91,
          'stageMin': {'deep': 92, 'rem': 104, 'light': 243, 'wake': 18},
        });
      });

      final times = await _service(mocked.dio).fetchTimes(id);

      expect(mocked.requests.single.uri.path, '/api/sleep/$encoded');
      expect(mocked.requests.single.uri.pathSegments, [
        'api',
        'sleep',
        'a/b?c#d%',
      ]);
      expect(times.id, id);
    });

    test('a session server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_sessionRoute, (server) => server.reply(500, null));

      await expectLater(
        _service(mocked.dio).fetchTimes('slp_01J'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('parses the factors that shaped a night\'s score', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_scoreRoute, (server) {
        server.reply(200, {
          'dayKey': '2026-12-06',
          'score': 81,
          'band': 'good',
          'factors': [
            {
              'key': 'asleep',
              'label': 'Time asleep',
              'value': 462,
              'unit': 'min',
              'need': 480,
              'rating': 'onTrack',
            },
            {
              'key': 'awakeAfterOnset',
              'label': 'Staying asleep',
              'value': 18,
              'unit': 'min',
              'rating': 'helping',
            },
          ],
          'thresholds': {
            'onTrackPct': 90,
            'holdingBackPct': 75,
            'awake': {
              'helpingMaxMin': 20,
              'onTrackMaxMin': 30,
              'holdingBackMaxMin': 45,
            },
          },
        });
      });

      final score = await _service(mocked.dio).fetchScore('2026-12-06');

      expect(score.score, 81);
      expect(score.hasScore, isTrue);
      expect(score.band, ReadinessBand.good);
      expect(score.factor('asleep')!.value, 462);
      expect(score.factor('asleep')!.need, 480);
      expect(score.factor('asleep')!.rating, SleepFactorRating.onTrack);
      expect(
        score.factor('awakeAfterOnset')!.rating,
        SleepFactorRating.helping,
      );
      expect(score.thresholds!.onTrackPct, 90);
      expect(score.thresholds!.awake!.helpingMaxMin, 20);
    });

    test('a score 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_scoreRoute, (server) => server.reply(404, null));

      final score = await _service(mocked.dio).fetchScore('2026-12-06');

      expect(score.dayKey, '2026-12-06');
      expect(score.score, 81);
      expect(score.factor('awakeAfterOnset')!.value, 18);
      expect(score.thresholds!.awake!.holdingBackMaxMin, 45);
    });

    test('a score server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_scoreRoute, (server) => server.reply(500, null));

      await expectLater(
        _service(mocked.dio).fetchScore('2026-12-06'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('a night the device did not score carries no score', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_scoreRoute, (server) {
        server.reply(200, {
          'dayKey': '2026-12-06',
          'score': null,
          'factors': <dynamic>[],
        });
      });

      final score = await _service(mocked.dio).fetchScore('2026-12-06');

      expect(score.hasScore, isFalse);
      expect(score.factors, isEmpty);
    });

    test('saves trimmed times and returns the recomputed session', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(
        _sessionRoute,
        (server) => server.reply(200, {
          'id': 'slp_01J',
          'dayKey': '2026-12-05',
          'nap': false,
          'start': '2026-12-05T17:40:00Z',
          'end': '2026-12-06T01:14:00Z',
          'originalStart': '2026-12-05T17:28:00Z',
          'originalEnd': '2026-12-06T01:14:00Z',
          'edited': true,
          'score': 85,
          'efficiencyPct': 93,
          'stageMin': {'deep': 88, 'rem': 104, 'light': 244, 'wake': 18},
        }),
      );

      final times = await _service(mocked.dio).saveTimes(
        'slp_01J',
        SleepTimesUpdate(
          start: DateTime.utc(2026, 12, 5, 17, 40),
          end: DateTime.utc(2026, 12, 6, 1, 14),
        ),
      );

      expect(times.edited, isTrue);
      expect(times.score, 85);
      expect(times.durationMin, 454);
      final sent = jsonDecode(
        utf8.decode(mocked.requests.single.data as List<int>),
      );
      expect(sent, {
        'start': '2026-12-05T17:40:00.000Z',
        'end': '2026-12-06T01:14:00.000Z',
      });
    });

    test('a save reports the day it changed', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(
        _sessionRoute,
        (server) => server.reply(200, {
          'id': 'slp_01J',
          'dayKey': '2026-12-05',
          'nap': false,
          'start': '2026-12-05T17:40:00Z',
          'end': '2026-12-06T01:14:00Z',
          'originalStart': '2026-12-05T17:28:00Z',
          'originalEnd': '2026-12-06T01:14:00Z',
          'edited': true,
          'score': 85,
          'efficiencyPct': 93,
          'stageMin': {'deep': 88, 'rem': 104, 'light': 244, 'wake': 18},
        }),
      );
      final service = _service(mocked.dio);
      final first = service.changes.first;

      await service.saveTimes(
        'slp_01J',
        SleepTimesUpdate(
          start: DateTime.utc(2026, 12, 5, 17, 40),
          end: DateTime.utc(2026, 12, 6, 1, 14),
        ),
      );

      expect(await first, '2026-12-05');
    });

    test('a failed save reports no change', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(
        _sessionRoute,
        (server) => server.reply(422, {'code': 'invalid_sleep_times'}),
      );
      final service = _service(mocked.dio);
      final events = <String>[];
      final subscription = service.changes.listen(events.add);
      addTearDown(subscription.cancel);

      await expectLater(
        service.saveTimes(
          'slp_01J',
          SleepTimesUpdate(
            start: DateTime.utc(2026, 12, 6, 4, 15),
            end: DateTime.utc(2026, 12, 6, 1, 40),
          ),
        ),
        throwsA(isA<ApiException>()),
      );
      await Future<void>.value();

      expect(events, isEmpty);
    });

    test('a marked day reaches the change stream', () async {
      final service = _service(_mockDio().dio);
      final first = service.changes.first;

      service.markChanged('2026-11-30');

      expect(await first, '2026-11-30');
    });

    test('invalid times throw the server message', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(_sessionRoute, (server) {
        server.reply(422, {
          'error': {
            'code': 'invalid_sleep_times',
            'message': 'Wake is before bed',
          },
        });
      });

      await expectLater(
        _service(mocked.dio).saveTimes(
          'slp_01J',
          SleepTimesUpdate(
            start: DateTime.utc(2026, 12, 6, 4, 15),
            end: DateTime.utc(2026, 12, 6, 1, 40),
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.clientError)
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.code, 'code', 'invalid_sleep_times')
              .having((e) => e.message, 'message', 'Wake is before bed'),
        ),
      );
    });

    test('a times write 404 is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPatch(
        _sessionRoute,
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(mocked.dio).saveTimes(
          'slp_01J',
          SleepTimesUpdate(
            start: DateTime.utc(2026, 12, 5, 23, 10),
            end: DateTime.utc(2026, 12, 6, 6, 44),
          ),
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('deletes a session without a body', () async {
      final mocked = _mockDio();
      mocked.adapter.onDelete(
        _sessionRoute,
        (server) => server.reply(204, null),
      );

      await expectLater(
        _service(mocked.dio).deleteSession('slp_01J'),
        completes,
      );
      expect(mocked.requests.single.method, 'DELETE');
      expect(mocked.requests.single.data, isNull);
    });

    test('a failed delete throws the server message', () async {
      final mocked = _mockDio();
      mocked.adapter.onDelete(_sessionRoute, (server) {
        server.reply(500, {
          'error': {'code': 'delete_failed', 'message': 'Nothing changed'},
        });
      });

      await expectLater(
        _service(mocked.dio).deleteSession('slp_01J'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.serverError)
              .having((e) => e.message, 'message', 'Nothing changed'),
        ),
      );
    });

    test('restores a deleted session', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(_restoreRoute, (server) => server.reply(200, {}));

      await expectLater(
        _service(mocked.dio).restoreSession('slp_01J'),
        completes,
      );
      expect(mocked.requests.single.method, 'POST');
      expect(mocked.requests.single.data, isNull);
    });

    test('a failed restore throws the server message', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(_restoreRoute, (server) {
        server.reply(409, {
          'error': {'code': 'hold_expired', 'message': 'The hold has ended'},
        });
      });

      await expectLater(
        _service(mocked.dio).restoreSession('slp_01J'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.conflict)
              .having((e) => e.code, 'code', 'hold_expired')
              .having((e) => e.message, 'message', 'The hold has ended'),
        ),
      );
    });

    test('parses the deleted sessions with their days left', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_deletedRoute, (server) {
        server.reply(200, {
          'count': 2,
          'items': [
            {
              'id': 'slp_01J',
              'dayKey': '2026-11-30',
              'start': '2026-11-30T17:28:00Z',
              'end': '2026-12-01T01:14:00Z',
              'nap': false,
              'score': 86,
              'deletedAt': '2026-12-01T09:00:00Z',
              'restoreUntil': '2026-12-08T09:00:00Z',
            },
            {
              'id': 'slp_02K',
              'dayKey': '2026-11-27',
              'start': '2026-11-27T08:40:00Z',
              'end': '2026-11-27T09:22:00Z',
              'nap': true,
              'deletedAt': '2026-12-04T09:00:00Z',
              'restoreUntil': '2026-12-11T09:00:00Z',
            },
          ],
        });
      });

      final deleted = await _service(mocked.dio).fetchDeleted();

      expect(deleted.count, 2);
      expect(deleted.isEmpty, isFalse);
      expect(deleted.items.first.dayKey, '2026-11-30');
      expect(deleted.items.first.durationMin, 466);
      expect(deleted.items.first.score, 86);
      expect(deleted.items.first.daysLeftAt(DateTime.utc(2026, 12, 2, 9)), 6);
      expect(deleted.items.last.nap, isTrue);
      expect(deleted.items.last.score, isNull);
      expect(deleted.items.last.durationMin, 42);
    });

    test('a deleted 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_deletedRoute, (server) => server.reply(404, null));

      final deleted = await _service(mocked.dio).fetchDeleted();

      expect(deleted.count, 2);
      expect(deleted.items.length, 2);
      expect(deleted.items.first.id, 'slp_01J');
      expect(deleted.items.last.nap, isTrue);
    });

    test('a deleted server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_deletedRoute, (server) => server.reply(500, null));

      await expectLater(
        _service(mocked.dio).fetchDeleted(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('parses one night against its plan with UTC alarm times', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_summaryRoute, (server) {
        server.reply(200, {
          'dayKey': _dayKey,
          'plan': {'bed': '22:30', 'wake': '06:30', 'sleepNeedMin': 480},
          'actual': {'bed': '23:04', 'wake': '06:41', 'asleepMin': 462},
          'deltas': {'bedMin': 34, 'wakeMin': 11},
          'alarm': {
            'firedAt': '2026-12-06T06:30:00Z',
            'skipped': false,
            'stoppedAt': '2026-12-06T06:31:00Z',
            'stopTaps': 1,
          },
          'streak': 3,
        });
      });

      final summary = await _service(mocked.dio).fetchMorningSummary(_dayKey);

      expect(summary.dayKey, _dayKey);
      expect(summary.plan!.wake, '06:30');
      expect(summary.actual!.asleepMin, 462);
      expect(summary.asleepDeltaMin, -18);
      expect(summary.deltas!.bedMin, 34);
      expect(summary.deltas!.wakeMin, 11);
      expect(summary.alarm!.firedAt, DateTime.utc(2026, 12, 6, 6, 30));
      expect(summary.alarm!.firedAt!.isUtc, isTrue);
      expect(summary.alarm!.stoppedAt, DateTime.utc(2026, 12, 6, 6, 31));
      expect(summary.alarm!.stopTaps, 1);
      expect(summary.alarm!.skipped, isFalse);
      expect(summary.streak, 3);
    });

    test('a summary without an alarm or a need has no asleep delta', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_summaryRoute, (server) {
        server.reply(200, {
          'dayKey': _dayKey,
          'actual': {'asleepMin': 402},
        });
      });

      final summary = await _service(mocked.dio).fetchMorningSummary(_dayKey);

      expect(summary.alarm, isNull);
      expect(summary.plan, isNull);
      expect(summary.asleepDeltaMin, isNull);
    });

    test('a summary 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_summaryRoute, (server) => server.reply(404, null));

      final summary = await _service(mocked.dio).fetchMorningSummary(_dayKey);

      expect(summary.dayKey, '2026-12-06');
      expect(summary.plan!.sleepNeedMin, 480);
      expect(summary.asleepDeltaMin, -18);
      expect(summary.streak, 3);
    });

    test('a summary server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_summaryRoute, (server) => server.reply(500, null));

      await expectLater(
        _service(mocked.dio).fetchMorningSummary(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('reads the wake alarm from its capability fixture', () async {
      final alarm = await _service(_mockDio().dio).fetchWakeAlarm();

      expect(alarm.enabled, isTrue);
      expect(alarm.onStrap, isTrue);
    });

    test('parses a night\'s vitals and UTC series times', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_vitalsRoute, (server) {
        server.reply(200, {
          'dayKey': _dayKey,
          'sleepStart': '2026-07-31T23:04:00Z',
          'sleepEnd': '2026-08-01T06:41:00Z',
          'hrMin': 47,
          'hrMinAt': '2026-08-01T03:12:00Z',
          'hrAvgAsleep': 54,
          'hrv': 52,
          'hrSeries': [
            {'ts': '2026-07-31T23:05:00Z', 'value': 58},
            {'ts': '2026-07-31T23:10:00Z', 'value': 56},
          ],
          'breathSeries': [
            {'ts': '2026-07-31T23:05:00Z', 'value': 14.2},
          ],
        });
      });

      final vitals = await _service(mocked.dio).fetchNightVitals(_dayKey);

      expect(mocked.requests.single.uri.path, '/api/nights/$_dayKey/vitals');
      expect(vitals.dayKey, _dayKey);
      expect(vitals.sleepStart, DateTime.utc(2026, 7, 31, 23, 4));
      expect(vitals.sleepEnd, DateTime.utc(2026, 8, 1, 6, 41));
      expect(vitals.hrMin, 47);
      expect(vitals.hrMinAt, DateTime.utc(2026, 8, 1, 3, 12));
      expect(vitals.hrAvgAsleep, 54);
      expect(vitals.hrv, 52);
      expect(vitals.hrSeries, hasLength(2));
      expect(vitals.hrSeries.last.value, 56);
      expect(vitals.breathSeries.single.value, 14.2);
    });

    test('a night vitals 404 without a code reads the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        _vitalsRoute,
        (server) => server.reply(404, null),
      );

      final vitals = await _service(mocked.dio).fetchNightVitals(_dayKey);

      expect(vitals.dayKey, '2026-12-06');
      expect(vitals.hrMin, 47);
      expect(vitals.hrAvgAsleep, 54);
      expect(vitals.hrSeries, hasLength(2));
      expect(vitals.sleepStart, DateTime.utc(2026, 12, 5, 23, 4));
    });

    test('a night vitals server error is not replaced by the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(
        _vitalsRoute,
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(mocked.dio).fetchNightVitals(_dayKey),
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

ApiConfigStorage _config() => ApiConfigStorage(
  _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
);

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

SleepService _service(Dio dio) =>
    SleepService(_config(), dio: dio, signer: _fixedSigner())
      ..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = [
  'assets/fixtures/routes/sleep-plan.json',
  'assets/fixtures/routes/sleep-id.json',
  'assets/fixtures/routes/sleep-deleted.json',
  'assets/fixtures/routes/sleep-score.json',
  'assets/fixtures/routes/morning-summary.json',
  'assets/fixtures/routes/night-vitals.json',
  'assets/fixtures/capabilities/strap-wake-alarm.json',
];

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
