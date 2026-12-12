import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('RewardsService', () {
    test('parses the served week, streak, bests and badges', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/rewards',
        (server) => server.reply(200, {
          'week': {
            'count': 2,
            'goal': 4,
            'days': ['2026-12-01', '2026-12-03'],
          },
          'streak': {
            'current': 2,
            'best': 4,
            'weeks': ['2026-11-23'],
          },
          'bests': [
            {
              'kind': 'longestRun',
              'value': 10200,
              'unit': 'm',
              'dayKey': '2026-12-04',
              'activityId': 'act_00Z',
            },
          ],
          'nextBadge': {'id': 'runs10', 'have': 7, 'need': 10, 'unit': 'runs'},
          'badges': {'earned': 6, 'total': 24},
        }),
      );

      final rewards = await _service(dio).fetch();

      expect(rewards.week.count, 2);
      expect(rewards.streak.current, 2);
      expect(rewards.best(BestKind.longestRun)!.value, 10200);
      expect(rewards.nextBadge!.remaining, 3);
      expect(rewards.badges.earned, 6);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/rewards', (server) => server.reply(404, null));

      final rewards = await _service(dio).fetch();

      expect(rewards.week.goal, 4);
      expect(rewards.streak.current, 6);
      expect(rewards.bestsSet, 5);
      expect(rewards.nextBadge!.have, 42);
      expect(rewards.badges.total, 24);
    });

    test('parses the badge list with its groups and progress', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/badges',
        (server) => server.reply(200, {
          'badges': [
            {
              'id': 'firstRun',
              'group': 'firsts',
              'earnedAt': '2026-10-02T07:10:00Z',
            },
            {
              'id': 'runs10',
              'group': 'milestones',
              'earnedAt': null,
              'have': 7,
              'need': 10,
              'unit': 'runs',
            },
          ],
        }),
      );

      final badges = await _service(dio).fetchBadges();

      expect(badges.badges.first.isEarned, isTrue);
      expect(badges.badges.first.earnedAt, DateTime.utc(2026, 10, 2, 7, 10));
      expect(badges.inGroup(BadgeGroup.milestones).single.need, 10);
      expect(badges.progress.earned, 1);
      expect(badges.progress.total, 2);
    });

    test('a 404 without a body reads the badges fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/badges', (server) => server.reply(404, null));

      final badges = await _service(dio).fetchBadges();

      expect(badges.badges, hasLength(24));
      expect(badges.inGroup(BadgeGroup.firsts), hasLength(12));
      expect(badges.inGroup(BadgeGroup.milestones), hasLength(8));
      expect(badges.inGroup(BadgeGroup.streaks), hasLength(4));
      expect(badges.progress.earned, 9);
      expect(
        badges.badges.firstWhere((badge) => badge.id == 'flag').measuredBy,
        'Measured by phone GPS',
      );
    });

    test('a 404 without a body reads the best fixture for the kind', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/bests/longestRun',
        (server) => server.reply(404, null),
      );

      final best = await _service(dio).fetchBest(BestKind.longestRun);

      expect(best.kind, BestKind.longestRun);
      expect(best.value, 10200);
      expect(best.unit, 'm');
      expect(best.dayKey, '2026-12-04');
      expect(best.activityId, 'act_00Z');
      expect(best.how, 'Quickest 5 km inside any run');
      expect(best.isSet, isTrue);
    });

    test('a server error is not replaced by the best fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/bests/longestRun',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetchBest(BestKind.longestRun),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/rewards', (server) => server.reply(500, null));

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
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

RewardsService _service(Dio dio) => RewardsService(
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

const _assets = [
  'assets/fixtures/routes/rewards.json',
  'assets/fixtures/routes/badges.json',
  'assets/fixtures/routes/bests-kind.json',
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
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
