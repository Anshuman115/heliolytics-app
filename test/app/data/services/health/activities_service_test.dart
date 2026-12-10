import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-08-01';
const _route = '$_baseUrl/api/activities?from=$_dayKey&to=$_dayKey';
const _rangeRoute =
    '$_baseUrl/api/activities?from=2026-07-03&to=2026-08-01';
const _detailPath = '/api/activities/act_01J';
const _detailRoute = '$_baseUrl$_detailPath';
const _detailFixtureAsset = 'assets/fixtures/routes/activities-id.json';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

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

      final activities = await _service(mocked.dio).fetchRange(
        '2026-07-03',
        '2026-08-01',
      );

      expect(activities, hasLength(1));
      expect(activities.single.sportName, 'Run');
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
          bundle: _MemoryBundle({
            _detailFixtureAsset: jsonEncode(_detailJson),
          }),
        );

      final detail = await service.fetchDetail('act_01J');

      expect(detail.title, 'Outdoor Running');
      expect(detail.zones, hasLength(6));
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
          bundle: _MemoryBundle({
            _detailFixtureAsset: jsonEncode(_detailJson),
          }),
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

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this._values);

  final Map<String, String> _values;

  @override
  Future<ByteData> load(String key) async {
    final value = _values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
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

ActivitiesService _service(Dio dio) =>
    ActivitiesService(_config(), dio: dio, signer: _fixedSigner());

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
