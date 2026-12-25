import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';

const _baseUrl = 'https://example.test';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('fixturesAllowed false (release)', () {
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
}

ApiService _service(Dio dio) =>
    ApiService(_config(), dio: dio)
      ..fixtures = _fixtures()
      ..fixturesAllowed = false;

WorkoutSessionService _workout(Dio dio) =>
    WorkoutSessionService(_config(), dio: dio)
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

ServerConnection _config() => testServer(url: _baseUrl);

FixtureStore _fixtures() => FixtureStore(bundle: MemoryAssetBundle(const {}));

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
