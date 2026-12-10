import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/app/data/services/health/health_data_revision.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';

final healthDataRefreshCoordinatorProvider =
    Provider<HealthDataRefreshCoordinator>((ref) {
      return HealthDataRefreshCoordinator(
        ref,
        pendingUploads: ref.read(pendingUploadInvalidationProvider),
      );
    });

class HealthDataRefreshCoordinator {
  HealthDataRefreshCoordinator(
    this._ref, {
    PendingUploadInvalidation? pendingUploads,
  }) : _pendingUploads = pendingUploads;

  final Ref _ref;

  /// A changed Cloud API destination drops any upload prepared for the old one.
  final PendingUploadInvalidation? _pendingUploads;

  Future<void> refreshDay(String dayKey) async {
    await _ref.read(dailyBundleCacheStorageProvider).delete(dayKey);
    _bumpRevision();
    await _ref.read(dayBundleProvider(dayKey).future);
  }


  /// Runs after a confirmed upload or profile recomputation.
  Future<void> afterSync() async {
    try {
      await _clearDiskCaches();
    } finally {
      _bumpRevision();
    }
  }

  Future<void> replaceApiConfiguration({
    required Future<void> Function() save,
  }) async {
    await _clearDiskCaches();
    await save();
    _ref.invalidate(apiConfiguredProvider);
    _bumpRevision();
    _pendingUploads?.invalidate();
  }

  Future<void> _clearDiskCaches() async {
    await _ref.read(dailyBundleCacheStorageProvider).clear();
  }

  void _bumpRevision() {
    _ref.read(healthDataRevisionProvider.notifier).state++;
  }
}
