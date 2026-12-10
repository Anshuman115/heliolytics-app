import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_health_config_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_provider.dart';
import 'package:heliolytics/app/data/services/sync/sync_committer.dart';
import 'package:heliolytics/app/data/services/sync/sync_coverage.dart';

/// The only construction site of [SyncOrchestratorService].
final syncOrchestratorServiceProvider = Provider<SyncOrchestratorService>((
  ref,
) {
  final service = SyncOrchestratorService(
    band: ref.read(bandSessionServiceProvider),
    auth: ref.read(authKeyStorageProvider),
    apiConfigured: () => ref.read(apiConfiguredProvider.future),
    reconcileWithinSession: (link) => ref
        .read(strapHealthConfigProvider.notifier)
        .reconcileWithinSession(link),
    fetchCoverage: () => ref.read(syncCoverageFetcherProvider)(),
    repository: () => ref.read(cloudSyncRepositoryProvider),
    afterUpload: () => ref.read(healthDataRefreshCoordinatorProvider).afterSync(),
  );
  ref.onDispose(() => service.onDelete());
  return service;
});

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

  Future<void> connect() => _service.connect();

  Future<bool> connectForSetup() => _service.connectForSetup();

  Future<void> startSetupSync(int backfillDays) =>
      _service.startSetupSync(backfillDays);

  Future<void> scheduleAutoConnect() => _service.scheduleAutoConnect();

  Future<UploadOutcome> retryLastUpload() => _service.retryLastUpload();
}

final syncOrchestratorProvider = NotifierProvider<SyncOrchestrator, String?>(
  SyncOrchestrator.new,
);
