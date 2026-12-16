import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/app/data/services/storage/upload_retry_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the retry state of the saved upload round trips', () async {
    await openMemorySettings();
    final storage = UploadRetryStorage(await SettingsStore.open());
    final at = DateTime.utc(2026, 12, 10, 9, 30);

    await storage.save(
      UploadRetryState(sessionId: 's1', attempts: 3, nextTryAt: at),
    );

    final loaded = UploadRetryStorage(await SettingsStore.open()).load()!;
    expect(loaded.sessionId, 's1');
    expect(loaded.attempts, 3);
    expect(loaded.nextTryAt, at);
  });

  test('nothing saved, cleared or unreadable reads as no state', () async {
    final settings = await openMemorySettings({
      UploadRetryStorage.storageKey: 'not json',
    });
    final storage = UploadRetryStorage(settings);

    expect(storage.load(), isNull);

    await storage.save(const UploadRetryState(sessionId: 's1'));
    expect(storage.load()!.nextTryAt, isNull);
    await storage.clear();
    expect(storage.load(), isNull);
  });

  test('a full success sets the last sync and clears the failing time', () async {
    final storage = SyncClocksStorage(await openMemorySettings());
    final failed = DateTime.utc(2026, 12, 10, 8);
    final done = DateTime.utc(2026, 12, 10, 9);

    await storage.saveFailingSince(failed);
    expect(storage.failingSince, failed);
    expect(storage.lastSyncDone, isNull);

    await storage.saveSyncDone(done);
    expect(storage.lastSyncDone, done);
    expect(storage.failingSince, isNull);
  });
}
