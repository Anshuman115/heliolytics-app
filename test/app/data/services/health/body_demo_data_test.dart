import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _assets = [
  'assets/fixtures/demo/metrics-hr.json',
  'assets/fixtures/demo/your-normal.json',
];

void main() {
  test('demo heart-rate detail serves latest, window and spots', () async {
    final detail = await _series().fetchHrDetail(todayDayKey());

    expect(detail.latest?.bpm, 68);
    expect(detail.minuteSummary?.avgBpm, 68);
    expect(detail.minuteSummary?.pointCount, 964);
    expect(detail.minuteSamples, isNotEmpty);
    expect(detail.secondBySecond?.points, hasLength(31));
    expect(detail.secondBySecond?.maxBpm, 131);
    expect(detail.spotReadings, hasLength(3));
  });

  test('demo bands cover all four overnight signals', () async {
    final normal = await _yourNormal().fetchDay(todayDayKey());

    expect(normal.baseline.nights, 14);
    expect(normal.baseline.isSettled, isTrue);
    expect(normal.signals.map((s) => s.id), ['hrv', 'rhr', 'breath', 'temp']);
    expect(normal.signal('hrv')?.today, 58);
    expect(normal.signal('rhr')?.today, 55);
    expect(normal.signal('breath')?.today, 14.2);
    expect(normal.signal('temp')?.today, 0.16);
  });
}

MetricSeriesService _series() =>
    MetricSeriesService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

YourNormalService _yourNormal() =>
    YourNormalService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

Dio _dio() {
  final dio = Dio();
  DioAdapter(dio: dio);
  return dio;
}

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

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
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
