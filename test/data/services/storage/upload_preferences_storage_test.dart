import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';

import '../../../support/memory_settings.dart';

void main() {
  test('Wi-Fi only starts off and upload after sync starts on', () async {
    final preferences = UploadPreferencesStorage(await openMemorySettings());

    expect(preferences.wifiOnly.value, isFalse);
    expect(preferences.afterSync.value, isTrue);
  });

  test('a saved Wi-Fi only choice stays on after a restart', () async {
    await openMemorySettings();
    await UploadPreferencesStorage(
      await SettingsStore.open(),
    ).setWifiOnly(true);

    final restarted = UploadPreferencesStorage(await SettingsStore.open());
    expect(restarted.wifiOnly.value, isTrue);
  });

  test('both choices survive a restart', () async {
    await openMemorySettings();
    final first = UploadPreferencesStorage(await SettingsStore.open());

    await first.setWifiOnly(false);
    await first.setAfterSync(false);

    final restarted = UploadPreferencesStorage(await SettingsStore.open());
    expect(restarted.wifiOnly.value, isFalse);
    expect(restarted.afterSync.value, isFalse);
  });

  test('turning a choice off does not turn the other off', () async {
    await openMemorySettings();
    final first = UploadPreferencesStorage(await SettingsStore.open());

    await first.setWifiOnly(false);

    final restarted = UploadPreferencesStorage(await SettingsStore.open());
    expect(restarted.wifiOnly.value, isFalse);
    expect(restarted.afterSync.value, isTrue);
  });
}
