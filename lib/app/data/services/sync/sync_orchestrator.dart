import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_provider.dart';
import 'package:heliolytics/app/data/services/sync/sync_coverage.dart';

/// The only construction site of [SyncOrchestratorService].
final syncOrchestratorServiceProvider = Provider<SyncOrchestratorService>((
  ref,
) {
  final service = SyncOrchestratorService(
    band: ref.read(bandSessionServiceProvider),
    auth: ref.read(authKeyStorageProvider),
    apiConfigured: () => ref.read(apiConfiguredProvider.future),
    reconcileWithinSession: (link) =>
        ref.read(strapHealthConfigServiceProvider).reconcileWithinSession(link),
    fetchCoverage: () => ref.read(syncCoverageFetcherProvider)(),
    repository: () => ref.read(cloudSyncRepositoryProvider),
    afterUpload: () => ref.read(healthDataRefreshCoordinatorProvider).afterSync(),
    pendingStore: ref.read(pendingUploadStoreProvider),
    invalidation: ref.read(pendingUploadInvalidationProvider),
  );
  // An upload frozen before the last restart is waiting again from here on.
  unawaited(service.restorePending());
  ref.onDispose(() => service.onDelete());
  return service;
});

/// The run's phase and last result. Busy UI reads this, never the lease.
class SyncRunNotifier extends Notifier<SyncRunSnapshot> {
  @override
  SyncRunSnapshot build() {
    ref.keepAlive();
    final service = ref.read(syncOrchestratorServiceProvider);
    final sub = service.run.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return service.run.value;
  }
}

final syncRunProvider = NotifierProvider<SyncRunNotifier, SyncRunSnapshot>(
  SyncRunNotifier.new,
);

/// Old screens' view of [SyncOrchestratorService] until Riverpod is removed
/// (ticket 105).
class SyncOrchestrator extends Notifier<String?> {
  late SyncOrchestratorService _service;

  @override
  String? build() {
    ref.keepAlive();
    _service = ref.read(syncOrchestratorServiceProvider);
    final sub = _service.lastError.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return _service.lastError.value;
  }

  Future<SyncRunOutcome> connect() => _service.connect();

  Future<bool> connectForSetup() => _service.connectForSetup();

  Future<SyncRunOutcome> startSetupSync() => _service.startSetupSync();

  Future<void> scheduleAutoConnect() => _service.scheduleAutoConnect();

  Future<SyncRunOutcome> retryLastUpload() => _service.retryLastUpload();
}

final syncOrchestratorProvider = NotifierProvider<SyncOrchestrator, String?>(
  SyncOrchestrator.new,
);
