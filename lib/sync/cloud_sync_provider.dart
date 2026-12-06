import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/services/sync_service.dart';
import 'package:heliolytics/sync/cloud_sync_repository.dart';

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(ref.watch(apiConfigStorageProvider));
});

final cloudSyncRepositoryProvider = Provider<CloudSyncRepository>((ref) {
  return ref.watch(syncServiceProvider);
});
