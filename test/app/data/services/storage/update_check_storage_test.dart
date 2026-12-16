import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('starts with the daily check on and no last check', () async {
    final settings = UpdateCheckStorage(await openMemorySettings());

    expect(settings.daily.value, isTrue);
    expect(settings.lastCheckedAt.value, isNull);
    expect(settings.lastResult.value, isNull);
  });

  test('the switch and the last check survive a restart', () async {
    final first = UpdateCheckStorage(await openMemorySettings());
    await first.setDaily(false);
    await first.recordCheck(
      UpdateCheckResult.available,
      at: DateTime.utc(2026, 12, 12, 7, 30),
    );

    final restarted = UpdateCheckStorage(await SettingsStore.open());

    expect(restarted.daily.value, isFalse);
    expect(restarted.lastCheckedAt.value, DateTime.utc(2026, 12, 12, 7, 30));
    expect(restarted.lastResult.value, UpdateCheckResult.available);
  });

  test('an unknown stored result reads as null', () async {
    final settings = UpdateCheckStorage(
      await openMemorySettings({UpdateCheckStorage.lastResultKey: 'maybe'}),
    );

    expect(settings.lastResult.value, isNull);
  });

  test('the result is stored by name', () async {
    final store = await openMemorySettings();
    final settings = UpdateCheckStorage(store);

    await settings.recordCheck(UpdateCheckResult.failed);

    expect(store.getString(UpdateCheckStorage.lastResultKey), 'failed');
    expect(settings.lastResult.value, UpdateCheckResult.failed);
  });

  test('an unreadable instant reads as no check', () async {
    final settings = UpdateCheckStorage(
      await openMemorySettings({UpdateCheckStorage.lastCheckedKey: 'soon'}),
    );

    expect(settings.lastCheckedAt.value, isNull);
  });

  test('a local instant is kept as UTC', () async {
    final store = await openMemorySettings();
    final settings = UpdateCheckStorage(store);

    await settings.recordCheck(
      UpdateCheckResult.offline,
      at: DateTime(2026, 12, 12, 7, 30),
    );

    expect(settings.lastCheckedAt.value!.isUtc, isTrue);
    expect(
      DateTime.parse(store.getString(UpdateCheckStorage.lastCheckedKey)!).isUtc,
      isTrue,
    );
  });
}
