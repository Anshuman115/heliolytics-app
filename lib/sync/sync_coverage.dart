import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/models/sync_coverage.dart';
import 'package:heliolytics/sync/cloud_sync_provider.dart';

final syncCoverageFetcherProvider =
    Provider<Future<SyncCoverage> Function()>((ref) {
      final service = ref.watch(syncServiceProvider);
      return () => service.fetchCoverage();
    });
