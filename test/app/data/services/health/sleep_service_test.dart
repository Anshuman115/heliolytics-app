import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/sleep_plan.dart';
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
const _summaryRoute = '$_baseUrl/api/morning-summary?date=$_dayKey';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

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

    test('reads the wake alarm switch from its capability fixture', () async {
      final alarm = await _service(_mockDio().dio).fetchWakeAlarm();

      expect(alarm.enabled, isTrue);
      expect(alarm.time, '06:30');
      expect(alarm.daysMask, '1111100');
      expect(alarm.patternName, 'Rise');
      expect(alarm.patternOnOffMs, [300, 200, 300, 200, 600]);
      expect(alarm.onStrap, isTrue);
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
  return (dio: dio, adapter: adapter);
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
  'assets/fixtures/routes/morning-summary.json',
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
