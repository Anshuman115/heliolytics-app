import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';

class HealthDataRefreshCoordinator {
  HealthDataRefreshCoordinator(
    this._bundleCache, {
    PendingUploadInvalidation? pendingUploads,
  }) : _pendingUploads = pendingUploads;

  final DailyBundleCacheStorage _bundleCache;

  /// A changed Cloud API destination drops any upload prepared for the old one.
  final PendingUploadInvalidation? _pendingUploads;

  /// Runs after a confirmed upload or profile recomputation.
  Future<void> afterSync() => _bundleCache.clear();

  Future<void> replaceApiConfiguration({
    required Future<void> Function() save,
  }) async {
    await _bundleCache.clear();
    await save();
    _pendingUploads?.invalidate();
  }
}
