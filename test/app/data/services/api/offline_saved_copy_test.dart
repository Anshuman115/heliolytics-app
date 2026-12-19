import 'dart:convert';

import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart'
    show MemCacheStore;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/signed_request.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';

const _baseUrl = 'https://example.test';
const _path = '/api/daily-metrics';
const _route = '$_baseUrl$_path';
const _day = '2026-06-01';
const _dayRoute = '$_route?from=$_day&to=$_day';
const _fixtureAsset = 'assets/fixtures/routes/daily-metrics.json';
const _demoAsset = 'assets/fixtures/demo/daily-metrics.json';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _otherKey =
    'phone.ff0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  late ConnectivityState connectivity;
  late Dio dio;
  late DioAdapter adapter;

  setUp(() {
    connectivity = ConnectivityState(store: MemCacheStore());
    Get.put(connectivity, permanent: true);
    dio = Dio(BaseOptions(validateStatus: (_) => true));
    adapter = DioAdapter(
      dio: dio,
      matcher: const UrlRequestMatcher(matchMethod: true),
    );
  });

  tearDown(() => Get.reset());

  group('saved copies', () {
    test('a GET that fails after a success returns the saved copy', () async {
      _replyDay(adapter);
      final service = _service(dio);
      final before = DateTime.now().toUtc();
      final day = await service.fetchDay(_day);
      final after = DateTime.now().toUtc();

      expect(day, isNotNull);
      expect(day!.steps, 4321);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);

      _goOffline(dio);
      final saved = await service.fetchDay(_day);

      expect(saved, isNotNull);
      expect(saved!.steps, 4321);
      expect(connectivity.offline.value, isTrue);
      final savedAt = connectivity.savedCopyAt.value;
      expect(savedAt, isNotNull);
      expect(savedAt!.isUtc, isTrue);
      expect(savedAt.isBefore(before), isFalse);
      expect(savedAt.isAfter(after), isFalse);
    });

    test('a timeout also serves the saved copy', () async {
      _replyDay(adapter);
      final service = _service(dio);
      await service.fetchDay(_day);

      _goOffline(dio, DioExceptionType.receiveTimeout);
      final saved = await service.fetchDay(_day);

      expect(saved!.steps, 4321);
      expect(connectivity.offline.value, isTrue);
      expect(connectivity.savedCopyAt.value, isNotNull);
    });

    test('the next reply from the network clears the saved copy', () async {
      _replyDay(adapter);
      final service = _service(dio);
      await service.fetchDay(_day);

      _goOffline(dio);
      await service.fetchDay(_day);
      expect(connectivity.offline.value, isTrue);
      expect(connectivity.savedCopyAt.value, isNotNull);

      dio.httpClientAdapter = adapter;
      _replyDay(adapter, steps: 4400);
      final fresh = await service.fetchDay(_day);

      expect(fresh!.steps, 4400);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);
    });

    test('a 500 is not replaced by the saved copy', () async {
      _replyDay(adapter);
      final service = _service(dio);
      await service.fetchDay(_day);

      adapter.onGet(_dayRoute, (server) {
        server.reply(500, {
          'error': {'code': 'boom'},
        });
      });
      final error = await _thrown(() => service.fetchDay(_day));

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.serverError);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);

      _goOffline(dio);
      final saved = await service.fetchDay(_day);

      expect(saved!.steps, 4321);
      expect(connectivity.offline.value, isTrue);
    });

    test('a 401 is not replaced by the saved copy', () async {
      _replyDay(adapter);
      final service = _service(dio);
      await service.fetchDay(_day);

      adapter.onGet(_dayRoute, (server) {
        server.reply(401, {
          'error': {'code': 'unauthorized'},
        });
      });
      final error = await _thrown(() => service.fetchDay(_day));

      expect(error, isA<ApiException>());
      expect((error as ApiException).type, ApiFailureType.unauthorized);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);
    });

    test(
      'a 404 still returns the fixture and keeps the last good copy',
      () async {
        _replyDay(adapter);
        final service = _service(dio)
          ..fixtures = FixtureStore(
            bundle: MemoryAssetBundle({
              _fixtureAsset: '{"days": [{"dayKey": "2026-06-02", "steps": 7}]}',
            }),
          );
        await service.fetchDay(_day);

        adapter.onGet(_dayRoute, (server) {
          server.reply(404, null);
        });
        final data = await service.getJsonObjectOrFixture(
          DailyMetricsService.path,
          query: {'from': _day, 'to': _day},
          fixture: 'daily-metrics',
        );

        expect(data, {
          'days': [
            {'dayKey': '2026-06-02', 'steps': 7},
          ],
        });
        expect(connectivity.offline.value, isFalse);

        _goOffline(dio);
        final saved = await service.fetchDay(_day);

        expect(saved!.steps, 4321);
        expect(connectivity.offline.value, isTrue);
      },
    );

    test('the same account still reads its saved copy offline', () async {
      _replyDay(adapter);
      await _service(dio).fetchDay(_day);

      _goOffline(dio);
      final saved = await _service(dio).fetchDay(_day);

      expect(saved!.steps, 4321);
      expect(connectivity.offline.value, isTrue);
    });

    test('another account never reads the first account saved copy', () async {
      _replyDay(adapter);
      await _service(dio).fetchDay(_day);

      final restarted = Dio(BaseOptions(validateStatus: (_) => true));
      _goOffline(restarted);
      final other = DailyMetricsService(
        ApiConfig.parse(_baseUrl, _otherKey),
        dio: restarted,
        signer: _fixedSigner(),
      );
      final error = await _thrown(() => other.fetchDay(_day));
      expect(error, isA<DioException>());

      _goOffline(dio);
      final error2 = await _thrown(() => _service(dio).fetchDay(_day));
      expect(error2, isA<DioException>());
    });

    test('no request carries an account header', () async {
      _replyDay(adapter);
      await _service(dio).fetchDay(_day);

      expect(adapter.history, isNotEmpty);
      for (final request in adapter.history) {
        final names = (request.request.headers ?? {}).keys.map(
          (k) => k.toLowerCase(),
        );
        expect(names, isNot(contains('x-heliolytics-account')));
      }
    });

    test('writes are never cached', () async {
      for (final method in ['POST', 'PUT', 'PATCH', 'DELETE']) {
        final writeDio = Dio(BaseOptions(validateStatus: (_) => true));
        final writeAdapter = DioAdapter(
          dio: writeDio,
          matcher: const UrlRequestMatcher(matchMethod: true),
        );
        writeAdapter.onRoute(
          _route,
          (server) => server.reply(200, <String, dynamic>{}),
          request: Request(method: _requestMethod(method)),
        );
        final service = _service(writeDio);
        await service.send(_write(method));

        _goOffline(writeDio);
        final error = await _thrown(() => service.send(_write(method)));

        expect(error, isA<DioException>(), reason: method);
        expect(
          (error as DioException).type,
          DioExceptionType.connectionError,
          reason: method,
        );
        expect(connectivity.offline.value, isFalse, reason: method);
        expect(connectivity.savedCopyAt.value, isNull, reason: method);
      }
    });

    test('a GET with no saved copy fails as before', () async {
      _goOffline(dio);
      final service = _service(dio);

      final error = await _thrown(() => service.fetchDay(_day));

      expect(error, isA<DioException>());
      expect((error as DioException).type, DioExceptionType.connectionError);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);
    });

    test('demo mode still reads fixtures only', () async {
      _goOffline(dio);
      final service = ApiService(_config(), dio: dio)
        ..demo = true
        ..fixtures = FixtureStore(
          bundle: MemoryAssetBundle({
            _demoAsset: '{"days": [{"dayKey": "2026-06-02", "steps": 11}]}',
          }),
        );

      final data = await service.getJsonObject(DailyMetricsService.path);

      expect(data, {
        'days': [
          {'dayKey': '2026-06-02', 'steps': 11},
        ],
      });
      expect(adapter.history, isEmpty);
      expect(connectivity.offline.value, isFalse);
      expect(connectivity.savedCopyAt.value, isNull);
    });
  });
}

ApiConfig _config() => ApiConfig.parse(_baseUrl, _apiKey);

RequestSigner _fixedSigner() => RequestSigner(
  now: () => 1760000000,
  nonce: () => '00112233445566778899aabbccddeeff',
);

DailyMetricsService _service(Dio dio) =>
    DailyMetricsService(_config(), dio: dio, signer: _fixedSigner());

void _replyDay(DioAdapter adapter, {int steps = 4321}) {
  adapter.onGet(_dayRoute, (server) {
    server.reply(200, {
      'days': [
        {'dayKey': _day, 'steps': steps},
      ],
    });
  });
}

/// Swaps the mock adapter for one that cannot reach the server.
void _goOffline(
  Dio dio, [
  DioExceptionType type = DioExceptionType.connectionError,
]) {
  dio.httpClientAdapter = _OfflineAdapter(type);
}

SignedRequest _write(String method) => SignedRequest(
  method: method,
  uri: Uri.parse(_route),
  body: Uint8List.fromList(utf8.encode('{"steps": 1}')),
  contentType: 'application/json',
);

RequestMethods _requestMethod(String method) => switch (method) {
  'POST' => RequestMethods.post,
  'PUT' => RequestMethods.put,
  'PATCH' => RequestMethods.patch,
  _ => RequestMethods.delete,
};

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}

class _OfflineAdapter implements HttpClientAdapter {
  _OfflineAdapter(this.type);

  final DioExceptionType type;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: type,
      message: 'No route to host',
    );
  }

  @override
  void close({bool force = false}) {}
}
