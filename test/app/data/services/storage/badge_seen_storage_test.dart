import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('reads null before anything was saved', () async {
    final storage = BadgeSeenStorage(await openMemorySettings());

    expect(await storage.read(), isNull);
  });

  test('saves a UTC instant that survives a restart', () async {
    final settings = await openMemorySettings();
    await BadgeSeenStorage(settings).save(DateTime.utc(2026, 12, 12, 7, 10));

    expect(
      settings.getString(BadgeSeenStorage.storageKey),
      '2026-12-12T07:10:00.000Z',
    );
    final restarted = BadgeSeenStorage(await SettingsStore.open());
    expect(await restarted.read(), DateTime.utc(2026, 12, 12, 7, 10));
  });

  test('a local instant is saved as UTC', () async {
    final storage = BadgeSeenStorage(await openMemorySettings());
    final local = DateTime.utc(2026, 12, 12, 7, 10).toLocal();

    await storage.save(local);

    expect(await storage.read(), DateTime.utc(2026, 12, 12, 7, 10));
  });

  test('an unparseable value reads as null', () async {
    final storage = BadgeSeenStorage(
      await openMemorySettings({BadgeSeenStorage.storageKey: 'yesterday'}),
    );

    expect(await storage.read(), isNull);
  });
}
