import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const String _storedUrl = 'https://saved.example';
const String _typedUrl = 'https://typed.example';
const String _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

final String _today = dayKeyFor(istToday());
final String _route = '$_typedUrl${ApiService.probePath}?day=$_today';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('ApiService.probe', () {
    test('sends today\'s daily metrics to the typed origin and key', () async {
      final store = _RecordingStore({
        apiBaseUrlStorageKey: _storedUrl,
        apiKeyStorageKey: _apiKey,
      });
      final mocked = _mockDio();
      Map<String, dynamic>? headers;
      mocked.adapter.onGet(_route, (server) {
        server.replyCallback(200, (options) {
          headers = Map<String, dynamic>.from(options.headers);
          return <String, dynamic>{'days': <dynamic>[]};
        });
      });

      final elapsed = await _service(mocked.dio, store).probe(_config);

      expect(elapsed, isA<Duration>());
      expect(elapsed, greaterThanOrEqualTo(Duration.zero));
      expect(headers, isNotNull, reason: 'the probe reached the typed origin');
      expect(
        (headers![RequestSigner.authHeaderName] as String),
        startsWith('phone.'),
      );
      expect(headers![RequestSigner.contentShaHeaderName], isNotEmpty);
      expect(store.reads, isEmpty, reason: 'probe must not read the setup');
      expect(store.writes, isEmpty, reason: 'probe must not save the setup');
    });

    test('maps a 401 like every other request', () async {
      final store = _RecordingStore({});
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(401, {
          'error': {'code': 'unauthorized', 'message': 'Unauthorized'},
        });
      });

      final error = await _thrown(
        () => _service(mocked.dio, store).probe(_config),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.unauthorized);
      expect(failure.statusCode, 401);
      expect(store.writes, isEmpty);
    });

    test('a 404 is an error, not a fixture', () async {
      final store = _RecordingStore({});
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, {
          'error': {'code': 'not_found'},
        });
      });

      final error = await _thrown(
        () => _service(mocked.dio, store).probe(_config),
      );

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.notFound);
      expect(store.writes, isEmpty);
    });

    test('propagates a timeout', () async {
      final store = _RecordingStore({});
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.throws(
          408,
          DioException(
            requestOptions: RequestOptions(path: ApiService.probePath),
            type: DioExceptionType.connectionTimeout,
          ),
        );
      });

      final error = await _thrown(
        () => _service(mocked.dio, store).probe(_config),
      );

      expect(error, isA<DioException>());
      expect((error as DioException).type, DioExceptionType.connectionTimeout);
      expect(store.writes, isEmpty);
    });
  });
}

ApiConfig get _config => ApiConfig.parse(_typedUrl, _apiKey);

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

ApiService _service(Dio dio, AuthKeyStore store) => ApiService(
  ApiConfigStorage(store),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
);

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}

class _RecordingStore implements AuthKeyStore {
  _RecordingStore(this.values);

  final Map<String, String> values;
  final List<String> reads = [];
  final List<String> writes = [];

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async {
    reads.add(key);
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writes.add(key);
    values[key] = value;
  }
}
