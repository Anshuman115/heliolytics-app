import 'dart:typed_data';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

import '../../../support/test_server.dart';

const _baseUrl = 'https://example.test';
const _path = '/api/daily-metrics';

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

    test('maps a 4xx error body', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(400, {
          'error': {'code': 'bad_request', 'message': 'x'},
        });
      });

      final error = await _thrown(
        () => _service(mocked.dio).getJsonObject(_path),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.clientError);
      expect(failure.statusCode, 400);
      expect(failure.code, 'bad_request');
      expect(failure.message, 'x');
      expect(failure.path, _path);
    });

    test('maps a 503', () async {
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.reply(503, {
          'error': {'code': 'unavailable'},
        });
      });

      final error = await _thrown(
        () => _service(mocked.dio).getJsonObject(_path),
      );

      expect(error, isA<ApiException>());
      final failure = error as ApiException;
      expect(failure.type, ApiFailureType.serverBusy);
      expect(failure.statusCode, 503);
      expect(failure.code, 'unavailable');
    });

    test('propagates timeouts', () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final mocked = _mockDio();
        mocked.adapter.onGet(_route, (server) {
          server.throws(
            408,
            DioException(
              requestOptions: RequestOptions(path: _path),
              type: type,
            ),
          );
        });

        final error = await _thrown(
          () => _service(mocked.dio).getJsonObject(_path),
        );

        expect(error, isA<DioException>());
        expect((error as DioException).type, type);
      }
    });

    test('reads give up first and uploads last', () async {
      final mocked = _mockDio();
      mocked.dio.options
        ..sendTimeout = const Duration(seconds: 30)
        ..receiveTimeout = const Duration(seconds: 30);
      final limits = <String, Duration?>{};
      mocked.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            limits['${options.method} ${options.uri.path}'] =
                options.receiveTimeout;
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: '{}',
              ),
            );
          },
        ),
      );
      final service = _service(mocked.dio);

      await service.getJsonObject('/api/profile');
      await service.send(await service.buildJsonPut('/api/profile', const {}));
      await service.send(
        await service.buildMultipart(
          '/api/ingest',
          body: Uint8List(1),
          contentType: 'multipart/form-data; boundary=x',
        ),
      );

      expect(limits['GET /api/profile'], const Duration(seconds: 10));
      expect(limits['PUT /api/profile'], const Duration(seconds: 30));
      expect(limits['POST /api/ingest'], const Duration(minutes: 2));
    });

    test('propagates offline errors', () async {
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

      final error = await _thrown(
        () => _service(mocked.dio).getJsonObject(_path),
      );

      expect(error, isA<DioException>());
      expect((error as DioException).type, DioExceptionType.connectionError);
    });

    test('sends the token as a bearer header', () async {
      Map<String, dynamic>? headers;
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.replyCallback(200, (options) {
          headers = Map<String, dynamic>.from(options.headers);
          return <String, dynamic>{};
        });
      });

      await _service(mocked.dio).getJsonObject(_path);

      expect(headers!['Authorization'], 'Bearer $testToken');
    });

    test('a 401 signs out, and the next read asks no server', () async {
      final mocked = _mockDio();
      var calls = 0;
      mocked.adapter.onGet(_route, (server) {
        server.replyCallback(401, (_) {
          calls++;
          return {
            'error': {'code': 'unauthorized'},
          };
        });
      });
      final connection = testServer(url: _baseUrl);
      final service = ApiService(connection, dio: mocked.dio);

      for (var i = 0; i < 2; i++) {
        final error = await _thrown(() => service.getJsonObject(_path));
        expect((error as ApiException).type, ApiFailureType.unauthorized);
      }

      expect(calls, 1);
      expect(connection.status.value, ServerStatus.signedOut);
      expect(connection.account, 'server-a');
    });

    test('a late 401 for an older token keeps the new sign-in', () async {
      final connection = testServer(url: _baseUrl);
      final mocked = _mockDio();
      mocked.adapter.onGet(_route, (server) {
        server.replyCallback(401, (_) {
          unawaited(
            connection.signedIn(
              origin: Uri.parse(_baseUrl),
              serverId: 'server-a',
              token: 'hlt_new',
            ),
          );
          return <String, dynamic>{};
        });
      });

      await _thrown(
        () => ApiService(connection, dio: mocked.dio).getJsonObject(_path),
      );

      expect(connection.status.value, ServerStatus.signedIn);
      expect(connection.token, 'hlt_new');
    });
  });
}

ServerConnection _config() => testServer(url: _baseUrl);

_MockedDio _mockDio() {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final adapter = DioAdapter(
    dio: dio,
    matcher: const UrlRequestMatcher(matchMethod: true),
  );
  return (dio: dio, adapter: adapter);
}

ApiService _service(Dio dio) =>
    ApiService(_config(), dio: dio);

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}
