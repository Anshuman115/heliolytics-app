import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/health/activity/activity_history_provider.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/health_data_revision.dart';
import 'package:heliolytics/health/data/daily_bundle_cache_storage.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';

final healthDataRefreshCoordinatorProvider =
    Provider<HealthDataRefreshCoordinator>((ref) {
      return HealthDataRefreshCoordinator(ref);
    });

class HealthDataRefreshCoordinator {
  HealthDataRefreshCoordinator(this._ref);

  final Ref _ref;

  Future<void> refreshDay(String dayKey) async {
    await _ref.read(dailyBundleCacheStorageProvider).delete(dayKey);
    _bumpRevision();
    await _ref.read(dayBundleProvider(dayKey).future);
  }

  Future<void> refreshActivityHistory() async {
    _ref.invalidate(activityHistoryProvider);
    await _ref.read(activityHistoryProvider.future);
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
  }

  Future<void> _clearDiskCaches() async {
    await _ref.read(dailyBundleCacheStorageProvider).clear();
  }

  void _bumpRevision() {
    _ref.read(healthDataRevisionProvider.notifier).state++;
  }
}
