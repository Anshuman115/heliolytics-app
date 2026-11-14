import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/health/data/health_data_revision.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/sync/sync_log.dart';

/// Last confirmed cloud sync plus the last battery reading from the strap.
class SyncStatus {
  const SyncStatus({this.batteryPercent, this.lastSyncedAt});

  final int? batteryPercent;

  /// Confirmed backend `lastIngestAt` only. Null until the server reports one
  /// or while it cannot be reached.
  final DateTime? lastSyncedAt;
}

final syncStatusProvider = FutureProvider<SyncStatus>((ref) async {
  ref.watch(healthDataRevisionProvider);
  DateTime? lastSyncedAt;
  if (await ref.watch(apiConfiguredProvider.future)) {
    try {
      final coverage = await ref.read(metricsApiClientProvider).fetchCoverage();
      lastSyncedAt = coverage.lastIngestAt;
    } catch (error) {
      syncLog('sync status: coverage fetch failed', error: error);
    }
  }
  final battery = await ref.read(authKeyStorageProvider).readBattery();
  return SyncStatus(batteryPercent: battery, lastSyncedAt: lastSyncedAt);
});
