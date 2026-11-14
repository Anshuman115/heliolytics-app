import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/health/activity/activity_history_provider.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/sync/sync_status_provider.dart';
import 'package:heliolytics/health/data/daily_bundle_cache_storage.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';

final healthDataRefreshCoordinatorProvider =
    Provider<HealthDataRefreshCoordinator>((ref) {
      return HealthDataRefreshCoordinator(ref);
    });

class HealthDataRefreshCoordinator {
  HealthDataRefreshCoordinator(this._ref);

  final Ref _ref;

  void retryDay(String dayKey, {bool details = false, bool trends = false}) {
    _ref.invalidate(dayBundleProvider(dayKey));
    if (details) _ref.invalidate(detailMetricsProvider(dayKey));
    if (trends) _ref.invalidate(metricTrendProvider);
  }

  Future<void> refreshDay(
    String dayKey, {
    bool details = false,
    bool trends = false,
  }) async {
    await _ref.read(dailyBundleCacheStorageProvider).delete(dayKey);
    final loads = <Future<void>>[
      _ref.refresh(dayBundleProvider(dayKey).future).then((_) {}),
      if (details)
        _ref.refresh(detailMetricsProvider(dayKey).future).then((_) {}),
    ];
    if (trends) _ref.invalidate(metricTrendProvider);
    await Future.wait(loads, eagerError: true);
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
      _invalidateAllHealthData();
    }
  }

  Future<void> replaceApiConfiguration({
    required Future<void> Function() save,
  }) async {
    await _clearDiskCaches();
    await save();
    _ref.invalidate(apiConfiguredProvider);
    _invalidateAllHealthData();
  }

  Future<void> _clearDiskCaches() async {
    await _ref.read(dailyBundleCacheStorageProvider).clear();
  }

  void _invalidateAllHealthData() {
    _ref.invalidate(dayBundleProvider);
    _ref.invalidate(activityHistoryProvider);
    _ref.invalidate(detailMetricsProvider);
    _ref.invalidate(metricTrendProvider);
    _ref.invalidate(syncStatusProvider);
  }
}
