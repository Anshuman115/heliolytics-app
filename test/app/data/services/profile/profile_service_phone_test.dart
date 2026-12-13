import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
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
    test('a 405 uses the phone profile', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(405, null));

      final details = await _service(dio, phone: _ana).service.fetchProfile();

      expect(details.name, 'Ana');
      expect(details.sex, UserProfile.female);
      expect(details.heightCm, 165);
      expect(details.weightKg, 58);
    });

    test('a served profile wins over the phone profile', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet(_route, (server) => server.reply(200, {'name': 'Server'}));

      final details = await _service(dio, phone: _ana).service.fetchProfile();

      expect(details.name, 'Server');
    });

    test('a 405 with no phone profile throws', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(405, null));

      await expectLater(
        _service(dio).service.fetchProfile(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.clientError,
          ),
        ),
      );
    });

    test('a 404 with no phone profile keeps the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(_route, (server) => server.reply(404, null));

      final details = await _service(
        dio,
        fixtures: _fixtures(),
      ).service.fetchProfile();

      expect(details.name, 'Anshuman');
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

const _assets = ['assets/fixtures/routes/profile.json'];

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
