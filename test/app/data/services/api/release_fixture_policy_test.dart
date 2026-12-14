import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _getPath = '/api/daily-metrics';
const _writePath = '/api/review-write';
const _fixtureAsset = 'assets/fixtures/routes/daily-metrics.json';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('fixturesAllowed false (release)', () {
    test('a bare 404 GET throws instead of reading the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet('$_baseUrl$_getPath', (server) {
        server.reply(404, null);
      });

      final error = await _thrown(
        () => _service(
          mocked.dio,
        ).getJsonObjectOrFixture(_getPath, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('a bare 404 POST throws instead of reading the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        '$_baseUrl$_writePath',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(
        () => _service(mocked.dio).postJsonObjectOrFixture(
          _writePath,
          body: {'x': 1},
          fixture: 'daily-metrics',
        ),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('the daily export does not start from a fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        '$_baseUrl/api/exports',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(() => _export(mocked.dio).startDaily());

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('cancel does not return a fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        '$_baseUrl/api/exports/job-1/cancel',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(() => _export(mocked.dio).cancel('job-1'));

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('a restore upload does not report a fixture result', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        '$_baseUrl/api/imports',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(
        () => _import(mocked.dio).uploadZip(Uint8List(1)),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('a bare 404 workout upsert throws instead of the fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onPut(
        '$_baseUrl/api/workouts/w_01K',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(
        () => _workout(mocked.dio).upsert('w_01K', _workoutSession()),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('a capability fixture is unavailable', () async {
      final service = _service(_mockDio().dio);

      final error = await _thrown(() => service.capabilityFixture('steps'));

      expect(error, isA<CapabilityUnavailable>());
      expect((error as CapabilityUnavailable).name, 'steps');
      expect(error.toString(), 'CapabilityUnavailable: steps');
    });
  });

  group('fixturesAllowed true (debug and tests)', () {
    test('a bare 404 GET returns the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet('$_baseUrl$_getPath', (server) {
        server.reply(404, null);
      });

      final result = await _service(
        mocked.dio,
        allowed: true,
      ).getJsonObjectOrFixture(_getPath, fixture: 'daily-metrics');

      expect(result, {'days': <dynamic>[]});
    });

    test('a bare 404 POST still throws', () async {
      final mocked = _mockDio();
      mocked.adapter.onPost(
        '$_baseUrl$_writePath',
        (server) => server.reply(404, null),
        data: Matchers.any,
      );

      final error = await _thrown(
        () => _service(mocked.dio, allowed: true).postJsonObjectOrFixture(
          _writePath,
          body: {'x': 1},
          fixture: 'daily-metrics',
        ),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
    });

    test('a 404 with only a message is not a missing route', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet('$_baseUrl$_getPath', (server) {
        server.reply(404, {
          'error': {'message': 'x'},
        });
      });

      final error = await _thrown(
        () => _service(
          mocked.dio,
          allowed: true,
        ).getJsonObjectOrFixture(_getPath, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.notFound);
      expect(failure.message, 'x');
    });

    test('a 404 with an error code is not a missing route', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet('$_baseUrl$_getPath', (server) {
        server.reply(404, {
          'error': {'code': 'day_not_found'},
        });
      });

      final error = await _thrown(
        () => _service(
          mocked.dio,
          allowed: true,
        ).getJsonObjectOrFixture(_getPath, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).code, 'day_not_found');
    });
  });
}

ApiService _service(Dio dio, {bool allowed = false}) =>
    ApiService(_config(), dio: dio, signer: _fixedSigner())
      ..fixtures = _fixtures()
      ..fixturesAllowed = allowed;

ExportService _export(Dio dio) =>
    ExportService(_config(), dio: dio, signer: _fixedSigner())
      ..fixtures = _fixtures()
      ..fixturesAllowed = false;

ImportService _import(Dio dio) =>
    ImportService(_config(), dio: dio, signer: _fixedSigner())
      ..fixtures = _fixtures()
      ..fixturesAllowed = false;

WorkoutSessionService _workout(Dio dio) =>
    WorkoutSessionService(_config(), dio: dio, signer: _fixedSigner())
      ..fixtures = _fixtures()
      ..fixturesAllowed = false;

WorkoutSession _workoutSession() => WorkoutSession(
  sportId: 'run',
  state: WorkoutSessionState.recording,
  startedAt: DateTime.utc(2026, 12, 6, 17, 31),
  distanceM: 1240,
  paceSecPerKm: 348,
  elapsedSec: 432,
  steps: 3020,
);

ApiConfigStorage _config() => ApiConfigStorage(
  _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
);

RequestSigner _fixedSigner() => RequestSigner(
  now: () => 1760000000,
  nonce: () => '00112233445566778899aabbccddeeff',
);

FixtureStore _fixtures() =>
    FixtureStore(bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}));

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this._values);

  final Map<String, String> _values;

  @override
  Future<ByteData> load(String key) async {
    final value = _values[key];
    if (value == null) throw FlutterError('Unable to load asset: $key');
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
