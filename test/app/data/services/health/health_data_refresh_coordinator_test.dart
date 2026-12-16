import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';

void main() {
  test('a confirmed sync clears the saved day bundles', () async {
    final events = <String>[];
    final coordinator = HealthDataRefreshCoordinator(
      _RecordingBundleCache(events),
    );

    await coordinator.afterSync();

    expect(events, ['bundle-clear']);
  });

  test('config change clears caches before saving, then drops uploads', () async {
    final events = <String>[];
    final invalidation = PendingUploadInvalidation()
      ..add(() => events.add('upload-dropped'));
    final coordinator = HealthDataRefreshCoordinator(
      _RecordingBundleCache(events),
      pendingUploads: invalidation,
    );

    await coordinator.replaceApiConfiguration(
      save: () async => events.add('save'),
    );

    expect(events, ['bundle-clear', 'save', 'upload-dropped']);
  });
}

class _RecordingBundleCache extends DailyBundleCacheStorage {
  _RecordingBundleCache(this.events);
  final List<String> events;

  @override
  Future<void> clear() async => events.add('bundle-clear');

  @override
  Future<void> delete(String dayKey) async =>
      events.add('bundle-delete:$dayKey');
}
