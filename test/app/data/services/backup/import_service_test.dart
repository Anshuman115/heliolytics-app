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
import 'package:heliolytics/app/data/services/backup/import_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('ImportService', () {
    test('uploads the zip and reads what the restore put back', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/imports',
        (server) =>
            server.reply(200, {'records': 4120, 'settings': 12, 'skipped': 0}),
        data: _zip(),
        headers: {Headers.contentTypeHeader: 'application/zip'},
      );

      final result = await _service(dio).uploadZip(_zip());

      expect(result.records, 4120);
      expect(result.settings, 12);
      expect(result.skipped, 0);
      expect(result.nothingNew, isFalse);
    });

    test('a 404 without a body is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/imports',
        (server) => server.reply(404, null),
        data: _zip(),
        headers: {Headers.contentTypeHeader: 'application/zip'},
      );

      await expectLater(
        _service(dio).uploadZip(_zip()),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
        reason: 'a write must never report a fixture as success',
      );
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/imports',
        (server) => server.reply(500, null),
        data: _zip(),
        headers: {Headers.contentTypeHeader: 'application/zip'},
      );

      await expectLater(
        _service(dio).uploadZip(_zip()),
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

Uint8List _zip() => Uint8List.fromList([0x50, 0x4b, 0x03, 0x04]);


Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

ImportService _service(Dio dio) => ImportService(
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

const _assets = ['assets/fixtures/routes/import-result.json'];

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
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
