import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';

const _key =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('config change clears caches before invalidating health data', () async {
    final events = <String>[];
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

    final firstWrite = events.indexWhere((event) => event.startsWith('write:'));
    expect(firstWrite, isNonNegative);
    expect(events.take(firstWrite).toSet(), {'bundle-clear'});
    expect(store.values['api_base_url'], 'https://new.example');
    expect(store.values['api_key'], _key);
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
