import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';

import '../../../support/memory_settings.dart';
import '../../../support/test_server.dart';

const _baseUrl = 'https://example.test';
const _route = '$_baseUrl/api/profile';

const _ana = UserProfile(
  name: 'Ana',
  birthDate: null,
  sex: UserProfile.female,
  heightCm: 165,
  weightKg: 58,
);

void main() {
  group('fetchProfile', () {
    test('a 405 is an error, never the phone profile', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(405, null));

      await expectLater(
        _service(dio, phone: _ana).service.fetchProfile(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.clientError,
          ),
        ),
      );
    });

    test(
      'a 404 with an error body is an error, not the phone profile',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          _route,
          (server) => server.reply(404, {
            'error': {'code': 'not_found', 'message': 'No'},
          }),
        );

        await expectLater(
          _service(dio, phone: _ana).service.fetchProfile(),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'not_found'),
          ),
        );
      },
    );

    test('a 404 with no body is an error, not the phone profile', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(404, null));
      final mocked = _service(dio, phone: _ana);

      await expectLater(
        mocked.service.fetchProfile(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
      expect(mocked.service.showingPhoneCopy.value, isFalse);
    });

    test('a served profile wins over the phone profile', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet(_route, (server) => server.reply(200, {'name': 'Server'}));
      final mocked = _service(dio, phone: _ana);

      final details = await mocked.service.fetchProfile();

      expect(details.name, 'Server');
      expect(mocked.service.showingPhoneCopy.value, isFalse);
    });

    test(
      'a 200 with every field null is an empty profile, not the phone',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          _route,
          (server) =>
              server.reply(200, {for (final key in _servedKeys) key: null}),
        );
        final mocked = _service(dio, phone: _ana);

        final details = await mocked.service.fetchProfile();

        expect(details.name, isNull);
        expect(details.birthDate, isNull);
        expect(details.sleepNeedMin, isNull);
        expect(mocked.service.showingPhoneCopy.value, isFalse);
      },
    );

    test('a server error is rethrown, not the phone profile', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(500, null));

      await expectLater(
        _service(dio, phone: _ana).service.fetchProfile(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test(
      'a network failure shows the phone profile and the offline flag',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          _route,
          (server) => server.throws(
            0,
            DioException.connectionError(
              requestOptions: RequestOptions(path: _route),
              reason: 'offline',
            ),
          ),
        );
        final mocked = _service(dio, phone: _ana);

        final details = await mocked.service.fetchProfile();

        expect(details.name, 'Ana');
        expect(details.sex, UserProfile.female);
        expect(details.heightCm, 165);
        expect(details.weightKg, 58);
        expect(mocked.service.showingPhoneCopy.value, isTrue);
      },
    );

    test('the phone profile marks the app as showing a saved copy', () async {
      final connectivity = Get.put(ConnectivityState());
      addTearDown(Get.reset);
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        _route,
        (server) => server.throws(
          0,
          DioException.connectionError(
            requestOptions: RequestOptions(path: _route),
            reason: 'offline',
          ),
        ),
      );

      await _service(dio, phone: _ana).service.fetchProfile();

      expect(connectivity.offline.value, isTrue);
      expect(connectivity.savedCopyAt.value, isNull);
    });

    test(
      'a network failure with no phone profile does not mark offline',
      () async {
        final connectivity = Get.put(ConnectivityState());
        addTearDown(Get.reset);
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          _route,
          (server) => server.throws(
            0,
            DioException.connectionError(
              requestOptions: RequestOptions(path: _route),
              reason: 'offline',
            ),
          ),
        );

        await expectLater(
          _service(dio).service.fetchProfile(),
          throwsA(isA<DioException>()),
        );

        expect(connectivity.offline.value, isFalse);
      },
    );

    test('a network failure with no phone profile rethrows', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        _route,
        (server) => server.throws(
          0,
          DioException.connectionError(
            requestOptions: RequestOptions(path: _route),
            reason: 'offline',
          ),
        ),
      );

      await expectLater(
        _service(dio).service.fetchProfile(),
        throwsA(isA<DioException>()),
      );
    });

    test('a newer live read beats a stale phone read', () {
      fakeAsync((async) {
        final dio = _dio();
        var calls = 0;
        dio.httpClientAdapter = _RecordingAdapter((options, body) async {
          calls++;
          if (calls == 1) {
            await Future<void>.delayed(const Duration(seconds: 2));
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'offline',
            );
          }
          return ResponseBody.fromString('{"name":"Server"}', 200);
        });
        final service = _service(dio, phone: _ana).service;

        final stale = service.fetchProfile();
        final fresh = service.fetchProfile();
        async.elapse(const Duration(seconds: 3));

        UserProfileDetails? staleResult;
        UserProfileDetails? freshResult;
        unawaited(stale.then((value) => staleResult = value));
        unawaited(fresh.then((value) => freshResult = value));
        async.flushMicrotasks();

        expect(freshResult?.name, 'Server');
        expect(staleResult?.name, 'Ana');
        expect(service.showingPhoneCopy.value, isFalse);
      });
    });
  });

  group('uploadPhoneProfile', () {
    test('an upload sends the phone profile', () async {
      final dio = _dio();
      final hits = _putHits(dio);
      final mocked = _service(dio, phone: _ana);

      await mocked.service.uploadPhoneProfile();

      expect(hits.bodies, hasLength(1));
      expect(jsonDecode(utf8.decode(hits.bodies.single)), _ana.toWireJson());
    });

    test('an old phone copy never replaces the server profile', () async {
      final dio = _dio();
      final hits = _putHits(dio, serverName: 'Server');
      final mocked = _service(dio, phone: _ana);

      await mocked.service.uploadPhoneProfile();

      expect(hits.bodies, isEmpty);
    });

    test('an edit made offline is sent after a restart, then forgotten', () async {
      final offline = _dio()
        ..httpClientAdapter = _RecordingAdapter(
          (options, body) async => throw DioException.connectionError(
            requestOptions: options,
            reason: 'down',
          ),
        );
      await expectLater(
        _service(offline).service.submitProfile(_ana),
        throwsA(isA<DioException>()),
      );
      final dio = _dio();
      final hits = _putHits(dio, serverName: 'Server');
      final restarted = _service(dio);

      await restarted.service.uploadPhoneProfile();
      await restarted.service.uploadPhoneProfile();

      expect(hits.bodies, hasLength(1));
      expect(jsonDecode(utf8.decode(hits.bodies.single)), _ana.toWireJson());
    });

    test('an owed edit is shown over the served profile until sent', () async {
      final dio = _dio();
      _putHits(dio, status: 500, serverName: 'Server');
      final mocked = _service(dio);
      await expectLater(
        mocked.service.submitProfile(_ana),
        throwsA(isA<ApiException>()),
      );

      expect((await mocked.service.fetchProfile()).name, 'Ana');
    });

    test('extras the server refused are not sent again', () async {
      final dio = _dio();
      final hits = _putHits(dio, status: 422);
      final mocked = _service(dio);
      await expectLater(
        mocked.service.submitProfileExtras(
          activityLevel: null,
          onBetaBlockers: true,
          pregnant: false,
          sleepNeedMin: 450,
        ),
        throwsA(isA<ApiException>()),
      );

      await mocked.service.uploadPhoneProfile();

      expect(hits.bodies, hasLength(1));
    });

    test('an upload with no phone profile sends nothing', () async {
      final dio = _dio();
      final hits = _putHits(dio);
      final mocked = _service(dio);

      await mocked.service.uploadPhoneProfile();

      expect(hits.bodies, isEmpty);
    });

    test('a failing PUT does not throw', () async {
      final dio = _dio();
      final hits = _putHits(dio, status: 500);
      final mocked = _service(dio, phone: _ana);

      await mocked.service.uploadPhoneProfile();

      expect(hits.bodies, hasLength(1));
    });

    test('a second call while the PUT is pending sends one PUT', () {
      fakeAsync((async) {
        final dio = _dio();
        final hits = _putHits(dio, delay: const Duration(seconds: 1));
        final mocked = _service(dio, phone: _ana);

        unawaited(mocked.service.uploadPhoneProfile());
        unawaited(mocked.service.uploadPhoneProfile());
        async.elapse(const Duration(seconds: 2));

        expect(hits.bodies, hasLength(1));
      });
    });
  });
}

/// Answers every PUT to the profile route and records its body.
({List<Uint8List> bodies}) _putHits(
  Dio dio, {
  int status = 204,
  Duration? delay,
  String? serverName,
}) {
  final hits = (bodies: <Uint8List>[]);
  dio.httpClientAdapter = _RecordingAdapter((options, body) async {
    if (options.method == 'GET') {
      return ResponseBody.fromString(
        jsonEncode({
          for (final key in _servedKeys) key: null,
          'name': serverName,
        }),
        200,
      );
    }
    if (options.method == 'PUT') hits.bodies.add(body);
    if (delay != null) await Future<void>.delayed(delay);
    return ResponseBody.fromString('', status);
  });
  return hits;
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

({ProfileService service, ServerConnection config}) _service(
  Dio dio, {
  UserProfile? phone,
  FixtureStore? fixtures,
}) {
  final config = testServer(url: _baseUrl);
  // The in-memory store takes a write at once; only its disk copy is async.
  if (phone != null) {
    unawaited(
      testSettings.set(userProfileStorageKey, jsonEncode(phone.toWireJson())),
    );
  }
  final service = ProfileService(
    config,
    phone: UserProfileStorage(testSettings),
    dio: dio,
  )..fixtures = fixtures ?? _fixtures();
  return (service: service, config: config);
}

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

/// Every key `GET /api/profile` serves, each null on a profile never saved.
const _servedKeys = [
  'name',
  'birthDate',
  'sex',
  'heightCm',
  'weightKg',
  'units',
  'timeFormat',
  'weekStart',
  'activityLevel',
  'onBetaBlockers',
  'pregnant',
  'sleepNeedMin',
  'sleepNeedSource',
  'sleepNeedAgeRangeMin',
  'sleepNeedAgeRangeMax',
];

const _assets = ['assets/fixtures/demo/profile.json'];

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._respond);

  final Future<ResponseBody> Function(RequestOptions options, Uint8List body)
  _respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chunks = requestStream == null
        ? <Uint8List>[]
        : await requestStream.toList();
    final body = Uint8List.fromList([for (final chunk in chunks) ...chunk]);
    return _respond(options, body);
  }

  @override
  void close({bool force = false}) {}
}

