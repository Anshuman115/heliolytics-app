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
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('NudgesService', () {
    test('parses the served health nudges for the day', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/nudges?filter=health&from=$_dayKey&to=$_dayKey',
        (server) {
          server.reply(200, {
            'unread': 1,
            'counts': {'all': 1, 'health': 1, 'system': 0},
            'items': [
              {
                'id': 'ndg_07',
                'type': 'highHeartRate',
                'value': 128,
                'unit': 'bpm',
                'at': '2026-11-30T06:12:00Z',
                'atRest': true,
                'read': false,
                'clientId': null,
                'link': {'dayKey': _dayKey, 'metric': 'hr'},
              },
            ],
          });
        },
      );

      final nudges = await _service(dio).fetchHealthDay(_dayKey);

      expect(nudges.unread, 1);
      expect(nudges.counts.health, 1);
      expect(nudges.items, hasLength(1));
      final nudge = nudges.items.single;
      expect(nudge.id, 'ndg_07');
      expect(nudge.type, 'highHeartRate');
      expect(nudge.value, 128);
      expect(nudge.unit, 'bpm');
      expect(nudge.at, DateTime.utc(2026, 11, 30, 6, 12));
      expect(nudge.atRest, isTrue);
      expect(nudge.read, isFalse);
      expect(nudge.clientId, isNull);
      expect(nudge.link?.dayKey, _dayKey);
      expect(nudge.link?.metric, 'hr');
    });

    test('parses a nudge kind with no value or rest flag', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/nudges?filter=health&from=$_dayKey&to=$_dayKey',
        (server) => server.reply(200, {
          'unread': 0,
          'counts': {'all': 1, 'health': 1, 'system': 0},
          'items': [
            {
              'id': 'ndg_08',
              'type': 'irregularRhythm',
              'at': '2026-11-30T02:15:00Z',
              'read': false,
              'clientId': null,
              'link': {'dayKey': _dayKey},
            },
          ],
        }),
      );

      final nudges = await _service(dio).fetchHealthDay(_dayKey);

      final nudge = nudges.items.single;
      expect(nudge.type, 'irregularRhythm');
      expect(nudge.value, isNull);
      expect(nudge.unit, isNull);
      expect(nudge.atRest, isNull);
      expect(nudge.link?.metric, isNull);
    });

    test('a filter and range reach the route as written', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/nudges?filter=all&from=2026-11-23&to=2026-11-29',
        (server) => server.reply(200, {
          'unread': 0,
          'counts': {'all': 0, 'health': 0, 'system': 0},
          'items': <Object?>[],
        }),
      );

      final nudges = await _service(
        dio,
      ).fetch(from: '2026-11-23', to: '2026-11-29');

      expect(nudges.items, isEmpty);
      expect(nudges.counts.all, 0);
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/nudges?filter=health&from=$_dayKey&to=$_dayKey',
        (server) => server.reply(404, null),
      );

      final nudges = await _service(dio).fetchHealthDay(_dayKey);

      expect(nudges.unread, 2);
      expect(nudges.counts.health, 2);
      expect(nudges.items, hasLength(2));
      expect(nudges.items.first.type, 'highHeartRate');
      expect(nudges.items.first.value, 128);
      expect(nudges.items.last.type, 'spo2Dip');
      expect(nudges.items.last.value, 88);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/nudges?filter=health&from=$_dayKey&to=$_dayKey',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetchHealthDay(_dayKey),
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

NudgesService _service(Dio dio) => NudgesService(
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

const _assets = ['assets/fixtures/routes/nudges.json'];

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
