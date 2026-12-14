import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';

const _baseUrl = 'https://example.test';
const _path = '/api/daily-metrics';
const _route = '$_baseUrl$_path';
const _fixtureAsset = 'assets/fixtures/routes/daily-metrics.json';
const _capabilityAsset = 'assets/fixtures/capabilities/steps.json';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('getJsonObjectOrFixture', () {
    test('404 without an error body returns the route fixture', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, null);
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final result = await service.getJsonObjectOrFixture(
        _path,
        fixture: 'daily-metrics',
      );

      expect(result, {'days': <dynamic>[]});
    });

    test("the backend's no-such-route 404 returns the route fixture", () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, {
          'error': {'code': 'not_found', 'message': 'no such route'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final result = await service.getJsonObjectOrFixture(
        _path,
        fixture: 'daily-metrics',
      );

      expect(result, {'days': <dynamic>[]});
    });

    test('404 with another error code still throws notFound', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, {
          'error': {'code': 'day_not_found', 'message': 'x'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(bundle: _MemoryBundle({}));

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.notFound);
      expect(failure.code, 'day_not_found');
    });

    test('404 with only a message still throws notFound', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, {
          'error': {'message': 'x'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.notFound);
      expect(failure.code, isNull);
      expect(failure.message, 'x');
    });

    test('404 without an error body and no fixture names the asset', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(404, null);
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(bundle: _MemoryBundle({}));

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<FixtureMissingError>());
      expect(
        error.toString(),
        'FixtureMissingError: $_fixtureAsset (not bundled)',
      );
    });

    test('offline errors do not fall back', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.throws(
          408,
          DioException(
            requestOptions: RequestOptions(path: _path),
            type: DioExceptionType.connectionError,
          ),
        );
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<DioException>());
      expect((error as DioException).type, DioExceptionType.connectionError);
    });

    test('timeouts do not fall back', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.throws(
          408,
          DioException(
            requestOptions: RequestOptions(path: _path),
            type: DioExceptionType.receiveTimeout,
          ),
        );
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<DioException>());
      expect((error as DioException).type, DioExceptionType.receiveTimeout);
    });

    test('500 does not fall back', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(500, null);
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      expect(
        (error as ApiException).type,
        ApiFailureType.serverError,
      );
    });

    test('401 does not fall back', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(401, {
          'error': {'code': 'unauthorized'},
        });
      });
      final service = _service(mocked.dio)
        ..fixtures = FixtureStore(
          bundle: _MemoryBundle({_fixtureAsset: '{"days": []}'}),
        );

      final error = await _thrown(
        () => service.getJsonObjectOrFixture(_path, fixture: 'daily-metrics'),
      );

      expect(error, isA<ApiException>());
      expect(
        (error as ApiException).type,
        ApiFailureType.unauthorized,
      );
    });
  });

  test('a non-object fixture names the asset and the reason', () async {
    final store = FixtureStore(
      bundle: _MemoryBundle({_fixtureAsset: '[1, 2]'}),
    );

    final error = await _thrown(() => store.route('daily-metrics'));

    expect(error, isA<FixtureMissingError>());
    expect(
      error.toString(),
      'FixtureMissingError: $_fixtureAsset (not a JSON object)',
    );
  });

  test('capabilityFixture loads a capability asset', () async {
    final service = ApiService(_config())
      ..fixtures = FixtureStore(
        bundle: _MemoryBundle({_capabilityAsset: '{"available": false}'}),
      );

    final result = await service.capabilityFixture('steps');

    expect(result, {'available': false});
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

ApiService _service(Dio dio) =>
    ApiService(_config(), dio: dio, signer: _fixedSigner());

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
