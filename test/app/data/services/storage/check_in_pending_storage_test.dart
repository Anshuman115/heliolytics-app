import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('each day keeps its own owed answer', () async {
    final pending = CheckInPendingStorage(await openMemorySettings());

    await pending.save('2026-11-30', 4);
    await pending.save('2026-11-29', 5);
    expect(await pending.read(), {'2026-11-30': 4, '2026-11-29': 5});

    await pending.clear('2026-11-30');
    expect(await pending.read(), {'2026-11-29': 5});
  });

  test('a newer answer for one day replaces only that day', () async {
    final pending = CheckInPendingStorage(await openMemorySettings());
    await pending.save('2026-11-30', 4);
    await pending.save('2026-11-29', 5);

    await pending.save('2026-11-30', 2);
    expect(await pending.read(), {'2026-11-30': 2, '2026-11-29': 5});
  });

  test('the owed answers survive a restart', () async {
    final first = CheckInPendingStorage(await openMemorySettings());
    await first.save('2026-11-30', 4);
    await first.save('2026-11-29', 5);

    final restarted = CheckInPendingStorage(await SettingsStore.open());
    expect(await restarted.read(), {'2026-11-30': 4, '2026-11-29': 5});
  });

  test('an answer kept by the one-answer build still reads', () async {
    final store = await openMemorySettings({
      CheckInPendingStorage.storageKey: '{"dayKey":"2026-11-30","score":4}',
    });

    expect(await CheckInPendingStorage(store).read(), {'2026-11-30': 4});
  });

  test('clearing the last answer removes the key', () async {
    final store = await openMemorySettings();
    final pending = CheckInPendingStorage(store);
    await pending.save('2026-11-30', 4);

    await pending.clear('2026-11-30');

    expect(store.getString(CheckInPendingStorage.storageKey), isNull);
  });

  test('a damaged value reads as nothing owed', () async {
    final store = await openMemorySettings({
      CheckInPendingStorage.storageKey: 'not json',
    });

    expect(await CheckInPendingStorage(store).read(), isEmpty);
  });
}
