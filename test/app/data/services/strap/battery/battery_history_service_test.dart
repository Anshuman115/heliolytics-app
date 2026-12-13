import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/battery_history.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _from = '2026-11-17';
const _to = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('BatteryHistoryService', () {
    test(
      'parses the points, the drain, the charges and last full charge',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          '$_baseUrl/api/battery-history?from=$_from&to=$_to',
          (server) {
            server.reply(200, {
              'from': _from,
              'to': _to,
              'points': [
                {
                  'at': '2026-11-29T18:00:00Z',
                  'level': 93,
                  'chargeState': 0,
                  'batteryLifeMin': 14100,
                  'chargeTimeMin': null,
                },
                {
                  'at': '2026-11-30T18:00:00Z',
                  'level': 84,
                  'chargeState': 0,
                  'batteryLifeMin': 12960,
                  'chargeTimeMin': null,
                },
              ],
              'drainPerDayPct': 9,
              'charges14': 2,
              'lastFullChargeAt': '2026-11-28T18:00:00Z',
            });
          },
        );

        final history = await _service(dio).fetch(from: _from, to: _to);

        expect(history.points, hasLength(2));
        expect(history.points.first.at, DateTime.utc(2026, 11, 29, 18));
        expect(history.points.first.level, 93);
        expect(history.points.first.chargeTimeMin, isNull);
        expect(history.drainPerDayPct, 9);
        expect(history.charges14, 2);
        expect(history.lastFullChargeAt, DateTime.utc(2026, 11, 28, 18));
      },
    );

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/battery-history?from=$_from&to=$_to',
        (server) => server.reply(404, null),
      );

      final history = await _service(dio).fetch(from: _from, to: _to);

      expect(history.from, '2026-11-17');
      expect(history.to, '2026-11-30');
      expect(history.points, hasLength(14));
      expect(history.drainPerDayPct, 9);
      expect(history.charges14, 2);
      expect(history.lastFullChargeAt, DateTime.utc(2026, 11, 28, 18));
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/battery-history?from=$_from&to=$_to',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetch(from: _from, to: _to),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('demo mode reads the demo file', () async {
      final service = _service(_dio())..demo = true;

      final history = await service.fetch(from: _from, to: _to);

      expect(history.points, hasLength(14));
      expect(history.drainPerDayPct, 9);
    });
  });

  group('BatteryHistory', () {
    test('round-trips through JSON keeping the null fields out', () {
      final history = BatteryHistory(
        from: _from,
        to: _to,
        points: [
          BatteryHistoryPoint(at: DateTime.utc(2026, 11, 30, 18), level: 84),
        ],
        drainPerDayPct: 9.5,
      );

      final json = history.toJson();

      expect(json['points'], [
        {'at': '2026-11-30T18:00:00.000Z', 'level': 84},
      ]);
      expect(json['drainPerDayPct'], 9.5);
      expect(json.containsKey('charges14'), isFalse);
      expect(json.containsKey('lastFullChargeAt'), isFalse);

      final back = BatteryHistory.fromJson(json);
      expect(back.points.single.at, DateTime.utc(2026, 11, 30, 18));
      expect(back.drainPerDayPct, 9.5);
      expect(back.charges14, isNull);
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

BatteryHistoryService _service(Dio dio) => BatteryHistoryService(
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

const _assets = [
  'assets/fixtures/routes/battery-history.json',
  'assets/fixtures/demo/battery-history.json',
];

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
