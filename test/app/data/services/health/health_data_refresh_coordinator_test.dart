import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/app/data/services/sync/sync_status_provider.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_revision.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';

const _key =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

DayMetric _day(String key) =>
    DayMetric(dayKey: key);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('refresh deletes the selected historical cache entry first', () async {
    const dayKey = '2026-08-01';
    final events = <String>[];
    final container = ProviderContainer(
      overrides: [
        dailyBundleCacheStorageProvider.overrideWithValue(
          _RecordingBundleCache(events),
        ),
        dayBundleProvider.overrideWith((ref, key) async {
          ref.watch(healthDataRevisionProvider);
          events.add('bundle-load:$key');
          return DayBundle(day: _day(key));
        }),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(healthDataRefreshCoordinatorProvider)
        .refreshDay(dayKey);

    expect(events, ['bundle-delete:$dayKey', 'bundle-load:$dayKey']);
  });

  test('config change clears caches before invalidating health data', () async {
    const dayKey = '2026-08-01';
    final events = <String>[];
    final builds = <String, int>{};
    void built(String name) => builds[name] = (builds[name] ?? 0) + 1;
    final store = _MemoryAuthKeyStore({
      'api_base_url': 'https://old.example',
      'api_key': _key,
    }, events);
    final container = ProviderContainer(
      overrides: [
        authKeyStoreProvider.overrideWithValue(store),
        dailyBundleCacheStorageProvider.overrideWithValue(
          _RecordingBundleCache(events),
        ),
        dayBundleProvider.overrideWith((ref, key) async {
          ref.watch(healthDataRevisionProvider);
          built('bundle');
          return DayBundle(day: _day(key));
        }),
        detailMetricsProvider.overrideWith((ref, key) async {
          ref.watch(healthDataRevisionProvider);
          built('detail');
          return const DetailMetrics();
        }),
        metricTrendRangeProvider.overrideWith((ref, range) async {
          ref.watch(healthDataRevisionProvider);
          built('trend');
          return const <DayMetric>[];
        }),
        syncStatusProvider.overrideWith((ref) async {
          ref.watch(healthDataRevisionProvider);
          built('status');
          return const SyncStatus();
        }),
      ],
    );
    addTearDown(container.dispose);

    await _loadHealthData(container, dayKey);
    expect(builds.values, everyElement(1));
    events.clear();

    final storage = container.read(apiConfigStorageProvider);
    await container
        .read(healthDataRefreshCoordinatorProvider)
        .replaceApiConfiguration(
          save: () =>
              storage.save(ApiConfig.parse('https://new.example', _key)),
        );

    final firstWrite = events.indexWhere((event) => event.startsWith('write:'));
    expect(firstWrite, isNonNegative);
    expect(events.take(firstWrite).toSet(), {'bundle-clear'});
    expect(store.values['api_base_url'], 'https://new.example');
    expect(store.values['api_key'], _key);

    await _loadHealthData(container, dayKey);
    expect(builds.values, everyElement(2));
  });

  test('config change drops a prepared upload', () async {
    final store = _MemoryAuthKeyStore({
      'api_base_url': 'https://old.example',
      'api_key': _key,
    }, []);
    final invalidation = PendingUploadInvalidation();
    var invalidations = 0;
    invalidation.add(() => invalidations++);
    final container = ProviderContainer(
      overrides: [
        authKeyStoreProvider.overrideWithValue(store),
        dailyBundleCacheStorageProvider.overrideWithValue(
          _RecordingBundleCache([]),
        ),
        pendingUploadInvalidationProvider.overrideWithValue(invalidation),
      ],
    );
    addTearDown(container.dispose);

    final storage = container.read(apiConfigStorageProvider);
    await container
        .read(healthDataRefreshCoordinatorProvider)
        .replaceApiConfiguration(
          save: () =>
              storage.save(ApiConfig.parse('https://new.example', _key)),
        );

    expect(invalidations, 1);
  });
}

Future<void> _loadHealthData(ProviderContainer container, String dayKey) async {
  await Future.wait<dynamic>([
    container.read(dayBundleProvider(dayKey).future),
    container.read(detailMetricsProvider(dayKey).future),
    container.read(metricTrendRangeProvider((from: '2026-07-26', to: dayKey)).future),
    container.read(syncStatusProvider.future),
  ]);
}

class _RecordingBundleCache extends DailyBundleCacheStorage {
  _RecordingBundleCache(this.events);
  final List<String> events;

  @override
  Future<void> clear() async => events.add('bundle-clear');

  @override
  Future<void> delete(String dayKey) async =>
      events.add('bundle-delete:$dayKey');
}

class _MemoryAuthKeyStore implements AuthKeyStore {
  _MemoryAuthKeyStore(this.values, this.events);
  final Map<String, String> values;
  final List<String> events;

  @override
  Future<void> delete(String key) async {
    events.add('delete:$key');
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    events.add('write:$key');
    values[key] = value;
  }
}
