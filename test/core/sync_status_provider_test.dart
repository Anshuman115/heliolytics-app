import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/sync/sync_coverage.dart';
import 'package:heliolytics/sync/sync_status_provider.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/core/secure_store/auth_key_store.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';

Map<String, DateTime?> _emptyTypes() => {
  for (final code in SyncCoverage.measuredTypeCodes) code: null,
};

void main() {
  test('a coverage failure leaves the last sync unknown but keeps battery', () async {
    final container = _container(
      client: _ThrowingClient(StateError('coverage failed')),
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
      client: _CoverageClient(
        SyncCoverage(
          hasData: true,
          types: _emptyTypes(),
          lastIngestAt: lastIngest,
          dataThrough: DateTime.now().subtract(const Duration(days: 40)),
        ),
      ),
    );
    addTearDown(container.dispose);

    final status = await container.read(syncStatusProvider.future);

    expect(status.lastSyncedAt, lastIngest);
    expect(status.batteryPercent, isNull);
  });
}

ProviderContainer _container({required MetricsApiClient client, int? battery}) {
  final store = _MemoryStore({
    if (battery != null) strapBatteryStorageKey: '$battery',
  });
  return ProviderContainer(
    overrides: [
      apiConfiguredProvider.overrideWith((ref) async => true),
      metricsApiClientProvider.overrideWithValue(client),
      authKeyStoreProvider.overrideWithValue(store),
    ],
  );
}

class _CoverageClient extends MetricsApiClient {
  _CoverageClient(this.coverage)
    : super(ApiConfigStorage(_MemoryStore(const {})), dio: Dio());

  final SyncCoverage coverage;

  @override
  Future<SyncCoverage> fetchCoverage() async => coverage;
}

class _ThrowingClient extends MetricsApiClient {
  _ThrowingClient(this.error)
    : super(ApiConfigStorage(_MemoryStore(const {})), dio: Dio());

  final Object error;

  @override
  Future<SyncCoverage> fetchCoverage() => Future.error(error);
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
