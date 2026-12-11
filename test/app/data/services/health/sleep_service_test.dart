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
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _route = '$_baseUrl/api/sleep?from=$_dayKey&to=$_dayKey';
const _planRoute = '$_baseUrl/api/sleep-plan';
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
          'updatedAt': '2026-12-05T21:10:00Z',
        });
      });

      final plan = await _service(mocked.dio).fetchPlan();

      expect(plan.sleepNeedMin, 480);
      expect(plan.bedtime, '22:45');
      expect(plan.windDownTime, '22:10');
      expect(plan.nightsWorn!.isLearning, isTrue);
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

const _assets = ['assets/fixtures/routes/sleep-plan.json'];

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
