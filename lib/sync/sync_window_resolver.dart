import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/sync/sync_window.dart';
import 'package:heliolytics/sync/sync_window_plan.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';

Future<SyncWindowPlan> resolveSyncWindow(Ref ref, {int? userBackfillDays}) async {
  final configured = await ref.read(apiConfiguredProvider.future);
  if (!configured) {
    return SyncWindow.plan(apiConfigured: false);
  }
  try {
    final cov = await ref.read(metricsApiClientProvider).fetchCoverage();
    return SyncWindow.plan(coverage: cov, userBackfillDays: userBackfillDays);
  } catch (e) {
    AppLogger.instance.log(
      'coverage fetch failed, using $initialSyncBackfillDays-day backfill',
      tag: 'sync',
      error: e,
    );
    return SyncWindow.plan(coverageFailed: true, userBackfillDays: userBackfillDays);
  }
}
