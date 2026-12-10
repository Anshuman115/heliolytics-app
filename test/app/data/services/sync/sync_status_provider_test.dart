import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_status_provider.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';

Map<String, DateTime?> _emptyTypes() => {
  for (final code in SyncCoverage.measuredTypeCodes) code: null,
};

void main() {
  test('a coverage failure leaves the last sync unknown but keeps battery', () async {
    final container = _container(
      fetchCoverage: () => Future.error(StateError('coverage failed')),
      battery: 63,
    );
    addTearDown(container.dispose);

    final status = await container.read(syncStatusProvider.future);

    expect(status.lastSyncedAt, isNull);
    expect(status.batteryPercent, 63);
  });

  test('the last sync is the confirmed lastIngestAt, not dataThrough', () async {
    final lastIngest = DateTime.now().subtract(const Duration(days: 4));
    final container = _container(
      fetchCoverage: () async => SyncCoverage(
        hasData: true,
        types: _emptyTypes(),
        lastIngestAt: lastIngest,
        dataThrough: DateTime.now().subtract(const Duration(days: 40)),
      ),
    );
    addTearDown(container.dispose);

    final status = await container.read(syncStatusProvider.future);

    expect(status.lastSyncedAt, lastIngest);
    expect(status.batteryPercent, isNull);
  });
}

ProviderContainer _container({
  required Future<SyncCoverage> Function() fetchCoverage,
  int? battery,
}) {
  final store = _MemoryStore({
    if (battery != null) strapBatteryStorageKey: '$battery',
  });
  return ProviderContainer(
    overrides: [
      apiConfiguredProvider.overrideWith((ref) async => true),
      syncCoverageFetcherProvider.overrideWithValue(fetchCoverage),
      authKeyStoreProvider.overrideWithValue(store),
    ],
  );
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
