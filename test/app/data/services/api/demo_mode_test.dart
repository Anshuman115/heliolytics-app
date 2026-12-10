import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _demoAsset = 'assets/fixtures/demo/daily-metrics.json';
const _routeAsset = 'assets/fixtures/routes/daily-metrics.json';

void main() {
  group('resolveDemoTokens', () {
    // 2026-12-10 20:00 UTC is 2026-12-11 01:30 IST: today is the IST day.
    final now = DateTime.utc(2026, 12, 10, 20);

    test('day tokens count back from today in IST', () {
      expect(
        resolveDemoTokens('["@D-0","@D-1","@D-31"]', now: now),
        '["2026-12-11","2026-12-10","2026-11-10"]',
      );
    });

    test('instant tokens are IST wall times as UTC instants', () {
      expect(
        resolveDemoTokens('"@T-1@07:10"', now: now),
        '"2026-12-10T01:40:00.000Z"',
      );
    });
  });

  test('every bundled demo day parses as a DayMetric', () {
    final raw = File(_demoAsset).readAsStringSync();
    final data = jsonDecode(resolveDemoTokens(raw)) as Map<String, dynamic>;
    final days = [
      for (final day in data['days'] as List)
        DayMetric.fromJson(day as Map<String, dynamic>),
    ];

    expect(days, hasLength(200));
    expect(days.last.dayKey, todayDayKey());
  });

  group('demo mode', () {
    test('reads the demo file without a server or API settings', () async {
      final service = _demoService({
        _demoAsset: '{"days": [{"dayKey": "@D-0", "steps": 4210}]}',
      });

      final result = await service.getJsonObject('/api/daily-metrics');

      expect(result, {
        'days': [
          {'dayKey': todayDayKey(), 'steps': 4210},
        ],
      });
    });

    test('a from/to query keeps only the days in range', () async {
      final service = _demoService({
        _demoAsset: jsonEncode({
          'days': [
            {'dayKey': '@D-3'},
            {'dayKey': '@D-2'},
            {'dayKey': '@D-1'},
            {'dayKey': '@D-0'},
          ],
          'unit': 'bpm',
        }),
      });
      final today = todayDayKey();

      final result = await service.getJsonObject(
        '/api/daily-metrics',
        query: {'from': shiftDayKey(today, -2), 'to': shiftDayKey(today, -1)},
      );

      expect(result, {
        'days': [
          {'dayKey': shiftDayKey(today, -2)},
          {'dayKey': shiftDayKey(today, -1)},
        ],
        'unit': 'bpm',
      });
    });

    test(
      'a list item without dayKey is kept by the IST day of startedAt',
      () async {
        final service = _demoService({
          'assets/fixtures/demo/activities.json': jsonEncode({
            'activities': [
              {'startedAt': '@T-5@09:00'},
              {'startedAt': '@T-1@00:30'},
            ],
          }),
        });
        final today = todayDayKey();

        final result = await service.getJsonObject(
          '/api/activities',
          query: {'from': shiftDayKey(today, -1), 'to': today},
        );

        expect((result['activities'] as List).length, 1);
      },
    );

    test('a route without demo data uses its route fixture', () async {
      final service = _demoService({_routeAsset: '{"days": []}'});

      final result = await service.getJsonObjectOrFixture(
        '/api/daily-metrics',
        fixture: 'daily-metrics',
      );

      expect(result, {'days': <dynamic>[]});
    });

    test('a write answers 200 without reaching the server', () async {
      final service = _demoService({});

      final request = await service.buildJsonPut('/api/profile', {'a': 1});
      final response = await service.send(
        request,
        await service.requireApiKey(),
      );

      expect(response.statusCode, 200);
    });
  });
}

/// A service with no API settings whose Dio answers nothing, so any request
/// that reached it would fail the test.
ApiService _demoService(Map<String, String> assets) {
  final dio = Dio();
  DioAdapter(dio: dio);
  return ApiService(ApiConfigStorage(_MemoryStore()), dio: dio)
    ..demo = true
    ..fixtures = FixtureStore(bundle: _MemoryBundle(assets));
}

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this._values);

  final Map<String, String> _values;

  @override
  Future<ByteData> load(String key) async {
    final value = _values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
}

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
