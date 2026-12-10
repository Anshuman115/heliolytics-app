import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/metrics_api_client.dart';

import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
void main() {
  test('API-derived providers report one configuration error type', () async {
    final container = ProviderContainer(overrides: [
      apiConfiguredProvider.overrideWith((ref) async => false),
    ]);
    addTearDown(container.dispose);
    final loads = <Future<Object?>>[
      container.read(dayBundleProvider('2026-08-01').future),
      container.read(detailMetricsProvider('2026-08-01').future),
      container.read(metricTrendRangeProvider((from: '2026-07-01', to: '2026-08-01')).future),
      container.read(metricComparisonProvider('2026-08-01').future),
    ];
    await Future.wait(loads.map((load) =>
      expectLater(load, throwsA(isA<ApiNotConfigured>()))));
  });

  test('sync refreshes visible trend and comparison history', () async {
    final client = _HistoryClient();
    final container = _container(client);
    addTearDown(container.dispose);
    const dayKey = '2026-08-01';
    const range = (from: '2026-07-02', to: '2026-07-31');
    expect(
      (await container.read(metricTrendRangeProvider(range).future)).single.restingHr,
      60,
    );
    expect(
      (await container.read(metricComparisonProvider(dayKey).future)).single.restingHr,
      60,
    );

    client.days = [const DayMetric(dayKey: '2026-07-31', restingHr: 72)];
    await container.read(healthDataRefreshCoordinatorProvider).afterSync();

    expect(
      (await container.read(metricTrendRangeProvider(range).future)).single.restingHr,
      72,
    );
    expect(
      (await container.read(metricComparisonProvider(dayKey).future)).single.restingHr,
      72,
    );
  });

  test('metric trend propagates request failures', () async {
    final expected = StateError('trend failed');
    final container = _container(_FailingTrendClient(expected));
    addTearDown(container.dispose);

    await expectLater(
      container.read(metricTrendRangeProvider((from: '2026-07-26', to: '2026-08-01')).future),
      throwsA(same(expected)),
    );
  });

  test('detail metrics propagate request failures', () async {
    final expected = StateError('series failed');
    final container = _container(_FailingDetailClient(expected));
    addTearDown(container.dispose);

    await expectLater(
      container.read(detailMetricsProvider('2026-08-01').future),
      throwsA(same(expected)),
    );
  });
}

ProviderContainer _container(MetricsApiClient client) => ProviderContainer(
  overrides: [
    apiConfiguredProvider.overrideWith((ref) async => true),
    metricsApiClientProvider.overrideWithValue(client),
  ],
);

class _FailingTrendClient extends _TestMetricsApiClient {
  _FailingTrendClient(this.error);

  final Object error;

  @override
  Future<List<DayMetric>> fetchDaysBetween({required String from, required String to}) =>
      Future.error(error);
}

class _FailingDetailClient extends _TestMetricsApiClient {
  _FailingDetailClient(this.error);

  final Object error;

  @override
  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) =>
      Future.error(error);

  @override
  Future<List<HeartRateSample>> fetchHeartRateForDay(String dayKey) async =>
      const [];

  @override
  Future<List<TempSample>> fetchTemperatureForDay(String dayKey) async =>
      const [];
}

class _HistoryClient extends _TestMetricsApiClient {
  List<DayMetric> days = [const DayMetric(dayKey: '2026-07-31', restingHr: 60)];

  @override
  Future<List<DayMetric>> fetchDaysBetween({
    required String from,
    required String to,
  }) async {
    return List.of(days);
  }
}

class _TestMetricsApiClient extends MetricsApiClient {
  _TestMetricsApiClient()
    : super(ApiConfigStorage(_EmptyAuthKeyStore()), dio: Dio());
}

class _EmptyAuthKeyStore implements AuthKeyStore {
  @override
  Future<void> delete(String key) async {}

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}
}
