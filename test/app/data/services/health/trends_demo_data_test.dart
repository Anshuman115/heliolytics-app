import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _assets = {
  'assets/fixtures/demo/daily-metrics.json': 'daily-metrics.json',
  'assets/fixtures/demo/metrics-series.json': 'metrics-series.json',
  'assets/fixtures/demo/metrics-hr.json': 'metrics-hr.json',
  'assets/fixtures/demo/sleep.json': 'sleep.json',
};

void main() {
  group('Trends demo data', () {
    test(
      'the daily, series and sleep files parse through the real services',
      () async {
        final service = _demoTrends();
        final today = todayDayKey();

        final series = await _seriesService().fetchSeriesForDay(today);
        expect(series, isNotEmpty);
        expect(
          series.where((sample) => sample.metric == HealthSeries.stress),
          hasLength(1440),
        );

        final hrvDay = await service.hrvDay(today);
        expect(hrvDay.value, 58);
        expect(hrvDay.points, 240);
        expect(hrvDay.average, isNotNull);

        final spo2Day = await service.spo2Day(today);
        expect(spo2Day.value, 96.4);
        expect(spo2Day.points, 288);

        final tempDay = await service.tempDay(today);
        expect(tempDay.minute.value, 0.16);
        expect(tempDay.minute.points, 412);
        expect(tempDay.minute.average, closeTo(0.1, 0.01));
        expect(tempDay.minute.min, -0.2);
        expect(tempDay.minute.max, 0.4);
        expect(tempDay.nightsInRange, isNotNull);

        final heartRateDay = await service.heartRateDay(today);
        expect(heartRateDay.value, 68);
        expect(heartRateDay.average, 68);
        expect(heartRateDay.points, 964);
        expect(heartRateDay.latestAt, isNotNull);

        final sdnn = await service.sdnn(
          dayKey: today,
          period: TrendPeriod.month,
        );
        expect(sdnn.hasSummary, isTrue);
        expect(sdnn.summary?.todayMs, 41);
        expect(sdnn.summary?.usualHigh30Ms, 46);
        expect(
          sdnn.points.where((point) => point.value != null),
          hasLength(30),
        );

        final sleep = await _sleepService().fetchDay(today);
        expect(sleep?.main, isNotNull);
        expect(sleep!.main!.stages, isNotEmpty);
        expect(sleep.main!.stagesTruncated, isFalse);

        final sleepDay = await service.sleepDay(today);
        expect(sleepDay.score, 81);
        expect(sleepDay.totalMins, 481);
        expect(sleepDay.stages, isNotEmpty);
        expect(sleepDay.stagesTruncated, isFalse);
        expect(sleepDay.sleepStress.hasData, isTrue);
        expect(sleepDay.sleepStress.highPercent, inInclusiveRange(5, 10));
        expect(sleepDay.vsPrior30AsleepMins, isNotNull);

        final stressDay = await service.stressDay(today);
        expect(stressDay.average, 18);
        expect(stressDay.hours, hasLength(24));
        expect(stressDay.hours.any((hour) => hour.value != null), isTrue);
        expect(stressDay.wholeDay.total, 1440);
        expect(stressDay.duringSleep.total, greaterThan(0));
        expect(stressDay.latestAt, isNotNull);

        final range = await service.recoveryTrend(
          dayKey: today,
          period: TrendPeriod.sixMonths,
        );
        expect(range.points, hasLength(12));
        expect(range.average, isNotNull);
        expect(range.goodDays + range.fairDays + range.lowDays, greaterThan(0));

        final recoveryDay = await service.recoveryDay(today);
        expect(recoveryDay.readiness, 64);
        expect(recoveryDay.baselineAverage, 71);
        expect(recoveryDay.nightsScored, 30);
        expect(recoveryDay.hrv.delta, 6);
        expect(recoveryDay.restingHr.delta, -1);
        expect(recoveryDay.breath.delta, 0);
        expect(recoveryDay.sleep.value, 81);
      },
    );

    test(
      'yesterday has the cut sleep timeline for the partial state',
      () async {
        final service = _demoTrends();
        final yesterday = shiftDayKey(todayDayKey(), -1);

        final sleepDay = await service.sleepDay(yesterday);

        expect(sleepDay.stagesTruncated, isTrue);
        expect(sleepDay.stages, isNotEmpty);
        expect(sleepDay.awakeMins, isNull);
      },
    );
  });
}

TrendsService _demoTrends() => TrendsService(
  dailyMetrics: _dailyService(),
  series: _seriesService(),
  sleep: _sleepService(),
  activities: _activitiesService(),
);

DailyMetricsService _dailyService() =>
    DailyMetricsService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

MetricSeriesService _seriesService() =>
    MetricSeriesService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

SleepService _sleepService() =>
    SleepService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

ActivitiesService _activitiesService() =>
    ActivitiesService(ApiConfigStorage(_MemoryStore()), dio: _dio())
      ..demo = true
      ..fixtures = _fixtures();

Dio _dio() {
  final dio = Dio();
  DioAdapter(dio: dio);
  return dio;
}

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final entry in _assets.entries)
      entry.key: File(entry.key).readAsStringSync(),
  }),
);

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
