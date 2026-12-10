import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_revision.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/sync/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_log.dart';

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
      final coverage = await ref.read(syncCoverageFetcherProvider)();
      lastSyncedAt = coverage.lastIngestAt;
    } catch (error) {
      syncLog('sync status: coverage fetch failed', error: error);
    }
  }
  final battery = await ref.read(authKeyStorageProvider).readBattery();
  return SyncStatus(batteryPercent: battery, lastSyncedAt: lastSyncedAt);
});
