import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_provider.dart';

final syncCoverageFetcherProvider =
    Provider<Future<SyncCoverage> Function()>((ref) {
      final service = ref.watch(syncServiceProvider);
      return () => service.fetchCoverage();
    });
