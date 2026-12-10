import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/metrics_api_client.dart';
import 'package:heliolytics/app/data/services/health/health_data_revision.dart';

/// Selected-day bundle: cache for finished days, three C3 requests otherwise.
/// A configured API with no data returns an empty bundle, which is distinct
/// from an unconfigured API and from a failed request.
final dayBundleProvider = FutureProvider.family<DayBundle, String>((
  ref,
  dayKey,
) async {
  ref.watch(healthDataRevisionProvider);
  final configured = await ref.watch(apiConfiguredProvider.future);
  if (!configured) throw const ApiNotConfigured();
  final cache = ref.watch(dailyBundleCacheStorageProvider);
  final isFinal = isFinalDayKey(dayKey);

  if (isFinal) {
    final cached = await cache.read(dayKey);
    if (cached != null) return cached;
  }


  final bundle = await ref
      .read(metricsApiClientProvider)
      .fetchDayBundle(dayKey);
  if (isFinal) await cache.write(dayKey, bundle);
  return bundle;
});
