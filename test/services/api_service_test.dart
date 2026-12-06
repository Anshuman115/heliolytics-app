import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/services/api_exception.dart';
import 'package:heliolytics/api/request_signer.dart';
import 'package:heliolytics/core/secure_store/auth_key_store.dart';
import 'package:heliolytics/services/api_service.dart';

const _baseUrl = 'https://example.test';
const _path = '/api/daily-metrics';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

/// Signed requests carry an absolute URI, so the mock matches that string.
const _route = '$_baseUrl$_path';

typedef _MockedDio = ({Dio dio, DioAdapter adapter});

void main() {
  group('ApiService', () {
    test('returns the JSON object for a 200 response', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(200, {'days': <dynamic>[]});
      });

      final result = await _service(mocked.dio).getJsonObject(_path);

      expect(result, {'days': <dynamic>[]});
    });

    test('maps a 4xx error body exactly like the old transport', () async {
      const body = {
        'error': {'code': 'bad_request', 'message': 'x'},
      };
      final serviceMock = _mockDio();
      final transportMock = _mockDio();
      serviceMock.adapter.onGet(_route, (server) {
        server.reply(400, body);
      });
      transportMock.adapter.onGet(_route, (server) {
        server.reply(400, body);
      });

      final serviceError = await _thrown(
        () => _service(serviceMock.dio).getJsonObject(_path),
      );
      final transportError = await _thrown(
        () => _transport(transportMock.dio).getJsonObject(_path),
      );

      expect(serviceError.runtimeType, transportError.runtimeType);
      expect(serviceError, isA<ApiException>());
      final error = serviceError as ApiException;
      expect(error.type, ApiFailureType.clientError);
      expect(error.statusCode, 400);
      expect(error.code, 'bad_request');
      expect(error.message, 'x');
      expect(error.path, _path);
    });

    test('maps a 503 exactly like the old transport', () async {
      final serviceMock = _mockDio();
      final transportMock = _mockDio();
      serviceMock.adapter.onGet(_route, (server) {
        server.reply(503, {
          'error': {'code': 'unavailable'},
        });
      });
      transportMock.adapter.onGet(_route, (server) {
        server.reply(503, {
          'error': {'code': 'unavailable'},
        });
      });

      final serviceError = await _thrown(
        () => _service(serviceMock.dio).getJsonObject(_path),
      );
      final transportError = await _thrown(
        () => _transport(transportMock.dio).getJsonObject(_path),
      );

      expect(serviceError.runtimeType, transportError.runtimeType);
      expect(serviceError, isA<ApiException>());
      final error = serviceError as ApiException;
      expect(error.type, ApiFailureType.serverBusy);
      expect(error.statusCode, 503);
      expect(error.code, 'unavailable');
    });

    test('propagates timeouts exactly like the old transport', () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final serviceMock = _mockDio();
        final transportMock = _mockDio();
        void throwsTimeout(DioAdapter adapter) {
          adapter.onGet(_route, (server) {
            server.throws(
              408,
              DioException(
                requestOptions: RequestOptions(path: _path),
                type: type,
              ),
            );
          });
        }

        throwsTimeout(serviceMock.adapter);
        throwsTimeout(transportMock.adapter);

        final serviceError = await _thrown(
          () => _service(serviceMock.dio).getJsonObject(_path),
        );
        final transportError = await _thrown(
          () => _transport(transportMock.dio).getJsonObject(_path),
        );

        expect(serviceError.runtimeType, transportError.runtimeType);
        expect(serviceError, isA<DioException>());
        expect((serviceError as DioException).type, type);
      }
    });

    test('propagates offline errors exactly like the old transport', () async {
      final serviceMock = _mockDio();
      final transportMock = _mockDio();
      void throwsOffline(DioAdapter adapter) {
        adapter.onGet(_route, (server) {
          server.throws(
            408,
            DioException(
              requestOptions: RequestOptions(path: _path),
              type: DioExceptionType.connectionError,
            ),
          );
        });
      }

      throwsOffline(serviceMock.adapter);
      throwsOffline(transportMock.adapter);

      final serviceError = await _thrown(
        () => _service(serviceMock.dio).getJsonObject(_path),
      );
      final transportError = await _thrown(
        () => _transport(transportMock.dio).getJsonObject(_path),
      );

      expect(serviceError.runtimeType, transportError.runtimeType);
      expect(serviceError, isA<DioException>());
      expect(
        (serviceError as DioException).type,
        DioExceptionType.connectionError,
      );
    });

    test(
      'signs headers exactly like the old transport and the fixture',
      () async {
        final fixture = _loadFixture();
        final vector = (fixture['vectors'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((entry) => entry['id'] == 'phone-get-daily');
        final query = _queryFrom(vector['rawQuery'] as String);
        final signedRoute = '$_route?${vector['rawQuery']}';

        Map<String, dynamic>? serviceHeaders;
        Map<String, dynamic>? transportHeaders;

        final serviceMock = _mockDio();
        serviceMock.adapter.onGet(signedRoute, (server) {
          server.replyCallback(200, (options) {
            serviceHeaders = Map<String, dynamic>.from(options.headers);
            return <String, dynamic>{};
          });
        });
        final transportMock = _mockDio();
        transportMock.adapter.onGet(signedRoute, (server) {
          server.replyCallback(200, (options) {
            transportHeaders = Map<String, dynamic>.from(options.headers);
            return <String, dynamic>{};
          });
        });

        await _service(serviceMock.dio).getJsonObject(_path, query: query);
        await _transport(transportMock.dio).getJsonObject(_path, query: query);

        expect(serviceHeaders, isNotNull);
        expect(transportHeaders, isNotNull);
        expect(
          serviceHeaders![RequestSigner.authHeaderName],
          transportHeaders![RequestSigner.authHeaderName],
        );
        expect(
          serviceHeaders![RequestSigner.authHeaderName],
          vector['authHeader'],
        );
        expect(
          serviceHeaders![RequestSigner.contentShaHeaderName],
          transportHeaders![RequestSigner.contentShaHeaderName],
        );
        expect(
          serviceHeaders![RequestSigner.contentShaHeaderName],
          vector['bodySha256'],
        );
      },
    );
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

MetricsApiTransport _transport(Dio dio) =>
    MetricsApiTransport(_config(), dio: dio, signer: _fixedSigner());

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}

Map<String, String> _queryFrom(String rawQuery) => {
  for (final pair in rawQuery.split('&'))
    pair.substring(0, pair.indexOf('=')): pair.substring(pair.indexOf('=') + 1),
};

Map<String, dynamic> _loadFixture() {
  final file = File('test/fixtures/signing.json');
  if (!file.existsSync()) {
    throw StateError('signing fixture is required: ${file.path}');
  }
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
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
