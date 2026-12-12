import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/app/release_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('ReleaseService', () {
    test('reads the newest release with its notes and APK', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/releases/latest',
        (server) => server.reply(200, {
          'version': '1.9.3',
          'notes': ['Fix sleep editing'],
          'apkUrl': 'https://example.invalid/app-1.9.3.apk',
          'sizeBytes': 25000000,
          'sha256': 'aa',
          'signingCert': 'sha256:11aa22bb33cc',
        }),
      );

      final release = await _service(dio).latest();

      expect(release.version, '1.9.3');
      expect(release.notes, ['Fix sleep editing']);
      expect(release.sizeBytes, 25000000);
      expect(release.hasApk, isTrue);
      expect(release.isVerifiable, isTrue);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/releases/latest',
        (server) => server.reply(404, null),
      );

      final release = await _service(dio).latest();

      expect(release.version, '1.9.2');
      expect(release.notes, ['Fix sleep editing', 'Faster sync']);
      expect(release.apkUrl, 'https://example.invalid/app-1.9.2.apk');
      expect(release.sizeBytes, 24300000);
      expect(release.sha256, hasLength(64));
      expect(release.signingCert, 'sha256:11aa22bb33cc');
    });

    test('a 404 in a release build does not read the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/releases/latest',
        (server) => server.reply(404, null),
      );

      final service = _service(dio)..fixturesAllowed = false;

      await expectLater(
        service.latest(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/releases/latest',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).latest(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

ReleaseService _service(Dio dio) => ReleaseService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/routes/releases-latest.json'];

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
