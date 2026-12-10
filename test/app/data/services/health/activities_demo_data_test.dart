import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _assets = [
  'assets/fixtures/demo/activities.json',
  'assets/fixtures/demo/activities-act_01J.json',
  'assets/fixtures/demo/activities-act_01M.json',
];

void main() {
  group('Activities demo data', () {
    test('the demo list carries ids and opens a workout detail', () async {
      final service = _demoService();
      final today = todayDayKey();

      final activities = await service.fetchDay(today);
      expect(activities, hasLength(2));
      expect(activities.first.id, 'act_01J');
      expect(activities.first.title, 'Outdoor Running');
      expect(activities.last.kind, ActivityKind.auto);

      final detail = await service.fetchDetail('act_01J');
      expect(detail.id, 'act_01J');
      expect(detail.dayKey, today);
      expect(detail.title, 'Outdoor Running');
      expect(detail.durationSec, 2538);
      expect(detail.avgHr, 148);
      expect(detail.maxHr, 176);
      expect(detail.zones, hasLength(6));
      expect(detail.zones.map((zone) => zone.sec), [
        60,
        200,
        540,
        960,
        600,
        180,
      ]);
    });

    test('an older workout has its own detail file', () async {
      final service = _demoService();
      final twoDaysAgo = shiftDayKey(todayDayKey(), -2);

      final activities = await service.fetchDay(twoDaysAgo);
      expect(activities, hasLength(2));

      final detail = await service.fetchDetail('act_01M');
      expect(detail.dayKey, twoDaysAgo);
      expect(detail.durationSec, 3100);
      expect(detail.zones.first.sec, 120);
    });
  });
}

ActivitiesService _demoService() =>
    ActivitiesService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = FixtureStore(
        bundle: _MemoryBundle({
          for (final asset in _assets) asset: File(asset).readAsStringSync(),
        }),
      );

Dio _dio() {
  final dio = Dio();
  DioAdapter(dio: dio);
  return dio;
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
