import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('WearSegmentsService', () {
    test('parses the day, the worn minutes and the segments', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?date=2026-12-06',
        (server) {
          server.reply(200, {
            'dayKey': '2026-12-06',
            'wornMin': 540,
            'partial': true,
            'thresholdMin': 600,
            'segments': [
              {'start': '06:40', 'end': '12:10', 'state': 'worn'},
              {'start': '12:10', 'end': '13:00', 'state': 'charging'},
              {'start': '13:00', 'end': '17:00', 'state': 'off'},
            ],
          });
        },
      );

      final day = await _service(dio).fetch(date: '2026-12-06');

      expect(day.dayKey, '2026-12-06');
      expect(day.wornMin, 540);
      expect(day.partial, isTrue);
      expect(day.thresholdMin, 600);
      expect(day.segments, hasLength(3));
      expect(day.segments[1].state, 'charging');
      expect(day.segments[1].start, '12:10');
    });

    test('a range reads one request, oldest day first', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?from=2026-12-05&to=2026-12-06',
        (server) {
          server.reply(200, {
            'days': [
              {
                'dayKey': '2026-12-05',
                'wornMin': 1300,
                'partial': false,
                'thresholdMin': 600,
                'segments': [],
              },
              {
                'dayKey': '2026-12-06',
                'wornMin': 0,
                'partial': true,
                'thresholdMin': 600,
                'segments': [],
              },
            ],
          });
        },
      );

      final range = await _service(
        dio,
      ).fetchRange(from: '2026-12-05', to: '2026-12-06');

      expect(range.days.map((d) => d.dayKey), ['2026-12-05', '2026-12-06']);
      expect(range.days.first.wornMin, 1300);
      expect(range.days.last.wornMin, 0);
      expect(range.days.last.partial, isTrue);
    });

    test('an empty day is null worn minutes and partial', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?date=2026-12-06',
        (server) => server.reply(200, {
          'dayKey': '2026-12-06',
          'wornMin': null,
          'partial': true,
          'thresholdMin': 600,
          'segments': [],
        }),
      );

      final day = await _service(dio).fetch(date: '2026-12-06');

      expect(day.wornMin, isNull);
      expect(day.partial, isTrue);
      expect(day.segments, isEmpty);
    });

    test('a segment that runs to midnight keeps its 24:00 end', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?date=2026-12-06',
        (server) => server.reply(200, {
          'dayKey': '2026-12-06',
          'wornMin': 60,
          'partial': true,
          'thresholdMin': 600,
          'segments': [
            {'start': '23:00', 'end': '24:00', 'state': 'worn'},
          ],
        }),
      );

      final day = await _service(dio).fetch(date: '2026-12-06');

      expect(day.segments.single.end, '24:00');
    });

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?date=2026-12-06',
        (server) => server.reply(404, null),
      );

      final day = await _service(dio).fetch(date: '2026-12-06');

      expect(day.dayKey, '2026-12-06');
      expect(day.wornMin, 1350);
      expect(day.partial, isFalse);
      expect(day.thresholdMin, 600);
      expect(day.segments, hasLength(3));
      expect(day.segments.last.end, '24:00');
    });

    test('a range 404 without a code reads the range fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?from=2026-12-05&to=2026-12-07',
        (server) => server.reply(404, null),
      );

      final range = await _service(
        dio,
      ).fetchRange(from: '2026-12-05', to: '2026-12-07');

      expect(range.days, hasLength(3));
      expect(range.days.last.wornMin, isNull);
      expect(range.days.last.partial, isTrue);
    });

    test('an invalid_date 400 throws the server code', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?from=2026-12-05&to=2026-12-01',
        (server) => server.reply(400, {
          'error': {'code': 'invalid_date', 'message': 'Bad range'},
        }),
      );

      await expectLater(
        _service(dio).fetchRange(from: '2026-12-05', to: '2026-12-01'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.clientError)
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.code, 'code', 'invalid_date'),
        ),
      );
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/wear-segments?date=2026-12-06',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).fetch(date: '2026-12-06'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('demo mode reads the demo files', () async {
      final service = _service(_dio())..demo = true;

      final day = await service.fetch(date: '2026-12-06');
      final today = todayDayKey();
      final from = shiftDayKey(today, -6);
      final range = await service.fetchRange(
        from: from,
        to: shiftDayKey(today, -1),
      );

      expect(day.wornMin, 1350);
      expect(day.segments, hasLength(3));
      expect(range.days, hasLength(6));
      expect(range.days.first.dayKey, from);
      expect(range.days[4].wornMin, isNull);
    });
  });

  group('WearSegmentsDay', () {
    test('keeps an explicit null wornMin and drops a null threshold', () {
      const empty = WearSegmentsDay(dayKey: '2026-12-06', partial: true);
      final json = empty.toJson();
      expect(json.containsKey('wornMin'), isTrue);
      expect(json['wornMin'], isNull);
      expect(json.containsKey('thresholdMin'), isFalse);
      expect(WearSegmentsDay.fromJson(json).wornMin, isNull);
    });

    test('round-trips through JSON keeping the null threshold out', () {
      const day = WearSegmentsDay(
        dayKey: '2026-12-06',
        wornMin: 540,
        segments: [WearSegment(start: '06:40', end: '12:10', state: 'worn')],
      );

      final json = day.toJson();

      expect(json['dayKey'], '2026-12-06');
      expect(json['wornMin'], 540);
      expect(json.containsKey('thresholdMin'), isFalse);
      expect(json['segments'], [
        {'start': '06:40', 'end': '12:10', 'state': 'worn'},
      ]);

      final back = WearSegmentsDay.fromJson(json);
      expect(back.wornMin, 540);
      expect(back.partial, isFalse);
      expect(back.thresholdMin, isNull);
      expect(back.segments.single.state, 'worn');
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

WearSegmentsService _service(Dio dio) => WearSegmentsService(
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
  'assets/fixtures/routes/wear-segments.json',
  'assets/fixtures/routes/wear-segments-range.json',
  'assets/fixtures/demo/wear-segments.json',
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
