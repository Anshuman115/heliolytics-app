import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _route = '$_baseUrl/api/profile';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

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
    test('a Cloud API save sends the phone profile', () async {
      final dio = _dio();
      final hits = _putHits(dio);
      final mocked = _service(dio, phone: _ana);

      await mocked.config.save(ApiConfig.parse(_baseUrl, _apiKey));
      await _settle();

      expect(hits.bodies, hasLength(1));
      expect(jsonDecode(utf8.decode(hits.bodies.single)), _ana.toWireJson());
    });

    test('a save with no phone profile sends nothing', () async {
      final dio = _dio();
      final hits = _putHits(dio);
      final mocked = _service(dio);

      await mocked.config.save(ApiConfig.parse(_baseUrl, _apiKey));
      await _settle();

      expect(hits.bodies, isEmpty);
    });

    test('a failing PUT does not escape the listener', () async {
      final dio = _dio();
      final hits = _putHits(dio, status: 500);
      final mocked = _service(dio, phone: _ana);

      await mocked.config.save(ApiConfig.parse(_baseUrl, _apiKey));
      await _settle();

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

/// Lets the upload fired by the config change run to its end.
Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Answers every PUT to the profile route and records its body.
({List<Uint8List> bodies}) _putHits(
  Dio dio, {
  int status = 204,
  Duration? delay,
}) {
  final hits = (bodies: <Uint8List>[]);
  dio.httpClientAdapter = _RecordingAdapter((options, body) async {
    if (options.method == 'PUT') hits.bodies.add(body);
    if (delay != null) await Future<void>.delayed(delay);
    return ResponseBody.fromString('', status);
  });
  return hits;
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

({ProfileService service, ApiConfigStorage config}) _service(
  Dio dio, {
  UserProfile? phone,
  FixtureStore? fixtures,
}) {
  final config = ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  );
  final service = ProfileService(
    config,
    phone: UserProfileStorage(
      _MemoryStore({
        if (phone != null)
          userProfileStorageKey: jsonEncode(phone.toWireJson()),
      }),
    ),
    dio: dio,
    signer: RequestSigner(
      now: () => 1760000000,
      nonce: () => '00112233445566778899aabbccddeeff',
    ),
  )..fixtures = fixtures ?? _fixtures();
  return (service: service, config: config);
}

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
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
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
