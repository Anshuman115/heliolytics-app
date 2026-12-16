import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/upload_preferences_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('both choices start on, as the page draws them', () async {
    final preferences = UploadPreferencesStorage(await openMemorySettings());

    expect(preferences.wifiOnly.value, isTrue);
    expect(preferences.afterSync.value, isTrue);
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
