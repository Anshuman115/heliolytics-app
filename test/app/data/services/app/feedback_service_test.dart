import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/app/feedback_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

const _note = FeedbackNote(
  kind: FeedbackKind.bug,
  text: 'Sleep strip is hard to read at night.',
  appVersion: '1.9.0',
  log: 'line one\nline two',
);

void main() {
  group('FeedbackService', () {
    test('sends the note and reads the reply', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/feedback',
        (server) => server.reply(200, {'id': 'fb_09', 'received': true}),
        data: utf8.encode(jsonEncode(_note.toJson())),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      final reply = await _service(dio).submit(_note);

      expect(reply.id, 'fb_09');
      expect(reply.received, isTrue);
    });

    test('a 404 without a body is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/feedback',
        (server) => server.reply(404, null),
        data: utf8.encode(jsonEncode(_note.toJson())),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      await expectLater(
        _service(dio).submit(_note),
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
        '$_baseUrl/api/feedback',
        (server) => server.reply(500, null),
        data: utf8.encode(jsonEncode(_note.toJson())),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      await expectLater(
        _service(dio).submit(_note),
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

FeedbackService _service(Dio dio) => FeedbackService(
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

const _assets = ['assets/fixtures/routes/feedback.json'];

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
