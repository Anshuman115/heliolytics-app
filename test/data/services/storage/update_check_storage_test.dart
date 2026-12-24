import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/update_check_storage.dart';

import '../../../support/memory_settings.dart';

void main() {
  test('starts with the daily check on and nothing seen', () async {
    final storage = UpdateCheckStorage(await openMemorySettings());

    expect(storage.daily.value, isTrue);
    expect(storage.lastCheckedAt.value, isNull);
    expect(storage.lastTriedAt, isNull);
    expect(storage.release.value, isNull);
  });

  test('the switch, the release and its time survive a restart', () async {
    final first = UpdateCheckStorage(await openMemorySettings());
    await first.setDaily(false);
    await first.recordRelease(
      const AppRelease(version: '1.0.6', notes: ['Faster sync']),
      at: DateTime(2026, 12, 12, 7, 30),
    );

    final restarted = UpdateCheckStorage(await SettingsStore.open());

    expect(restarted.daily.value, isFalse);
    expect(restarted.release.value!.version, '1.0.6');
    expect(restarted.release.value!.notes, ['Faster sync']);
    expect(restarted.lastCheckedAt.value!.isUtc, isTrue);
    expect(restarted.lastTriedAt, restarted.lastCheckedAt.value);
  });

  test('an answer with no release drops the old one', () async {
    final storage = UpdateCheckStorage(await openMemorySettings());
    final at = DateTime.utc(2026, 12, 12);
    await storage.recordRelease(const AppRelease(version: '1.0.6'), at: at);

    await storage.recordRelease(null, at: at);

    expect(storage.release.value, isNull);
    expect(UpdateCheckStorage(await SettingsStore.open()).release.value, isNull);
  });

  test('unreadable stored values read as nothing', () async {
    final storage = UpdateCheckStorage(
      await openMemorySettings({
        UpdateCheckStorage.lastCheckedKey: 'soon',
        UpdateCheckStorage.releaseKey: '{broken',
      }),
    );

    expect(storage.lastCheckedAt.value, isNull);
    expect(storage.release.value, isNull);
  });
}
