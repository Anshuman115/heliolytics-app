import 'dart:async';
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
      expect(goals.suggestion(GoalKind.steps), 11000);
      expect(goals.suggestion(GoalKind.activeKcal), isNull);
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
        (server) => server.reply(204, null),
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

    test('update keeps a target written after the screen read', () async {
      final saved = <GoalTargets>[];
      var stored = _storedGoals(steps: 11000);
      final service = _FakeGoalsService(
        onFetch: () async => stored,
        onSave: (targets) async => saved.add(targets),
      );

      // Another screen writes steps after this screen's read.
      stored = _storedGoals(steps: 12000);

      final targets = await service.update({GoalKind.sleepMin: 480});

      expect(targets.steps, 12000);
      expect(targets.sleepMin, 480);
      expect(saved.single.steps, 12000);
      expect(saved.single.sleepMin, 480);
    });

    test('two updates run in order', () async {
      final firstFetch = Completer<Goals>();
      final firstSave = Completer<void>();
      final firstFetchStarted = Completer<void>();
      final firstSaveStarted = Completer<void>();
      final saved = <GoalTargets>[];
      var fetches = 0;
      var saves = 0;
      final service = _FakeGoalsService(
        onFetch: () {
          fetches += 1;
          if (fetches == 1) {
            firstFetchStarted.complete();
            return firstFetch.future;
          }
          return Future.value(_storedGoals(steps: 12000));
        },
        onSave: (targets) {
          saves += 1;
          saved.add(targets);
          if (saves == 1) {
            firstSaveStarted.complete();
            return firstSave.future;
          }
          return Future.value();
        },
      );

      final first = service.update({GoalKind.sleepMin: 480});
      final second = service.update({GoalKind.sleepMin: 490});

      await firstFetchStarted.future;
      expect(fetches, 1);

      firstFetch.complete(_storedGoals());
      await firstSaveStarted.future;
      expect(fetches, 1);

      firstSave.complete();
      await first;
      await second;

      expect(fetches, 2);
      expect(saved.map((targets) => targets.sleepMin), [480, 490]);
      expect(saved.last.steps, 12000);
    });

    test('update may set every goal when none is stored', () async {
      final saved = <GoalTargets>[];
      final service = _FakeGoalsService(
        onFetch: () async => _storedGoals(
          steps: null,
          sleepMin: null,
          activeHours: null,
          workoutsPerWeek: null,
          activeKcal: null,
        ),
        onSave: (targets) async => saved.add(targets),
      );

      final targets = await service.update({
        GoalKind.steps: 10000,
        GoalKind.sleepMin: 465,
        GoalKind.activeHours: 10,
        GoalKind.workoutsPerWeek: 4,
        GoalKind.activeKcal: 450,
      });

      expect(targets.steps, 10000);
      expect(saved.single.activeKcal, 450);
    });

    test('parses the served shape with no goals set', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/goals',
        (server) => server.reply(200, {
          'steps': null,
          'sleepMin': null,
          'activeHours': null,
          'workoutsPerWeek': null,
          'activeKcal': null,
          'limits': {
            'steps': {'min': 1000, 'max': 50000, 'step': 500},
            'sleepMin': {'min': 300, 'max': 720, 'step': 15},
            'activeHours': {'min': 1, 'max': 24, 'step': 1},
            'workoutsPerWeek': {'min': 1, 'max': 14, 'step': 1},
            'activeKcal': {'min': 100, 'max': 2000, 'step': 50},
          },
          'suggested': null,
        }),
      );

      final goals = await _service(dio).fetch();

      expect(goals.isSet, isFalse);
      expect(goals.steps, isNull);
      expect(goals.suggested, isNull);
      expect(goals.limit(GoalKind.sleepMin).step, 15);
    });

    test('parses a suggestion with null goals inside it', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/goals',
        (server) => server.reply(200, {
          'steps': null,
          'sleepMin': null,
          'activeHours': null,
          'workoutsPerWeek': null,
          'activeKcal': null,
          'limits': {
            'steps': {'min': 1000, 'max': 50000, 'step': 500},
            'sleepMin': {'min': 300, 'max': 720, 'step': 15},
            'activeHours': {'min': 1, 'max': 24, 'step': 1},
            'workoutsPerWeek': {'min': 1, 'max': 14, 'step': 1},
            'activeKcal': {'min': 100, 'max': 2000, 'step': 50},
          },
          'suggested': {
            'steps': 8000,
            'sleepMin': null,
            'activeHours': null,
            'workoutsPerWeek': 3,
            'activeKcal': null,
          },
        }),
      );

      final goals = await _service(dio).fetch();

      expect(goals.suggestion(GoalKind.steps), 8000);
      expect(goals.suggestion(GoalKind.sleepMin), isNull);
      expect(goals.suggestion(GoalKind.workoutsPerWeek), 3);
    });

    test('offline fails the read and does not use the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/goals',
        (server) => server.throws(
          0,
          DioException.connectionError(
            requestOptions: RequestOptions(path: '/api/goals'),
            reason: 'offline',
          ),
        ),
      );

      await expectLater(_service(dio).fetch(), throwsA(isA<DioException>()));
    });

    test('a 500 on save is reported with its status', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/goals',
        (server) => server.reply(500, null),
        data: Matchers.any,
      );

      await expectLater(
        _service(dio).save(
          const GoalTargets(
            steps: 8000,
            sleepMin: 480,
            activeHours: 8,
            workoutsPerWeek: 4,
            activeKcal: 500,
          ),
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    test('a value outside its range reports the limit', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPut(
        '$_baseUrl/api/goals',
        (server) => server.reply(422, {
          'error': {
            'code': 'goal_out_of_range',
            'message':
                'steps must be an integer from 1000 to 50000 in '
                'increments of 500',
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
              .having(
                (e) => e.message,
                'message',
                'steps must be an integer from 1000 to 50000 in '
                    'increments of 500',
              ),
        ),
      );
    });
  });
}

const _limits = GoalLimits(
  steps: GoalLimit(min: 1000, max: 30000, step: 500),
  sleepMin: GoalLimit(min: 300, max: 720, step: 15),
  activeHours: GoalLimit(min: 1, max: 24, step: 1),
  workoutsPerWeek: GoalLimit(min: 1, max: 14, step: 1),
  activeKcal: GoalLimit(min: 100, max: 2000, step: 50),
);

Goals _storedGoals({
  int? steps = 11000,
  int? sleepMin = 465,
  int? activeHours = 10,
  int? workoutsPerWeek = 4,
  int? activeKcal = 400,
}) => Goals(
  limits: _limits,
  steps: steps,
  sleepMin: sleepMin,
  activeHours: activeHours,
  workoutsPerWeek: workoutsPerWeek,
  activeKcal: activeKcal,
);

class _FakeGoalsService extends GoalsService {
  _FakeGoalsService({required this.onFetch, required this.onSave})
    : super(
        ApiConfigStorage(
          _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
        ),
      );

  final Future<Goals> Function() onFetch;
  final Future<void> Function(GoalTargets targets) onSave;

  @override
  Future<Goals> fetch() => onFetch();

  @override
  Future<void> save(GoalTargets targets) => onSave(targets);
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
