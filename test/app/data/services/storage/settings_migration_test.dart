// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_migration.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

import '../../../../support/memory_settings.dart';
import '../../../../support/memory_store.dart';

const _authKey = '0102030405060708090a0b0c0d0e0f10';
const _mac = 'AA:BB:CC:DD:EE:FF';
const _pendingUpload = '{"version":1,"parts":[]}';

/// What an older build left in secure storage: secrets and settings together.
const _legacy = <String, String>{
  authKeyStorageKey: _authKey,
  strapMacStorageKey: _mac,
  FilePendingUploadStore.metadataKey: _pendingUpload,
  ThemeService.storageKey: 'dark',
  WakeBuzzStorage.storageKey: '1',
  WakeBuzzStorage.timeKey: '07:15',
  WakeBuzzStorage.patternKey: 'rise',
  WakeBuzzStorage.followPlanKey: '0',
  WindDownReminderStorage.leadKey: '30',
  UpdateCheckStorage.dailyKey: '0',
  BackupSettingsStorage.folderKey: 'Documents/Heliolytics',
  bandAlertsForwardCallsKey: 'false',
  StrapHealthPreferencesStorage.lowAlertKey: '85',
  userProfileStorageKey: '{"name":"Anshu","heightCm":178}',
  onboardingCompleteStorageKey: '1',
  strapNameStorageKey: 'HELIO',
  strapBatteryStorageKey: '84',
  strapLastFetchStorageKey: '2026-12-14T06:30:00.000Z',
  'heliolytics.workout_setup.run': '{"goal":"distance"}',
  // The Cloud API origin and key of builds before config.json.
  'api_base_url': 'https://api.example.com',
  'api_key': 'phone.old',
  'api_base_url_seed': 'https://seed.example.com',
  'api_key_seed': 'phone.seed',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FlutterSecureStorage secure;
  late SettingsStore settings;

  Future<void> migrate(Map<String, String> secrets) async {
    FlutterSecureStorage.setMockInitialValues({...secrets});
    secure = const FlutterSecureStorage();
    settings = await openMemorySettings();
    await moveSettingsOutOfSecureStorage(secure: secure, settings: settings);
  }

  test(
    'the owner keeps every setting, read back through its service',
    () async {
      await migrate(_legacy);

      expect(ThemeService(settings).mode.value, ThemeMode.dark);
      final wake = WakeBuzzStorage(settings);
      expect(wake.enabled.value, isTrue);
      expect(wake.time.value, '07:15');
      expect(wake.pattern.value, WakeBuzzPattern.rise);
      expect(wake.followPlan.value, isFalse);
      expect(WindDownReminderStorage(settings).leadMin.value, 30);
      expect(UpdateCheckStorage(settings).daily.value, isFalse);
      expect(
        BackupSettingsStorage(settings).folder.value,
        'Documents/Heliolytics',
      );
      final profiles = UserProfileStorage(settings);
      expect((await profiles.readProfile())?.name, 'Anshu');
      expect(await profiles.isOnboardingComplete(), isTrue);
      expect(settings.getInt(StrapHealthPreferencesStorage.lowAlertKey), 85);
      expect(
        (await BandAlertsPrefsStorage(settings).load()).forwardCalls,
        isFalse,
      );
      final auth = AuthKeyStorage(store: MemoryStore(), settings: settings);
      expect(await auth.readName(), 'HELIO');
      expect(await auth.readBattery(), 84);
      expect(await auth.readLastFetchAt(), DateTime.utc(2026, 12, 14, 6, 30));
      expect(
        (await WorkoutSetupStorage(settings).read('run'))?.goal.name,
        'distance',
      );
    },
  );

  test(
    'only the secrets stay in secure storage, less the old API keys',
    () async {
      await migrate(_legacy);

      expect(await secure.readAll(), {
        authKeyStorageKey: _authKey,
        strapMacStorageKey: _mac,
        FilePendingUploadStore.metadataKey: _pendingUpload,
      });
    },
  );

  test('it moves once and leaves later values alone', () async {
    await migrate({ThemeService.storageKey: 'dark'});
    expect(settings.getBool(settingsMigratedKey), isTrue);

    await secure.write(key: ThemeService.storageKey, value: 'light');
    await moveSettingsOutOfSecureStorage(secure: secure, settings: settings);

    expect(settings.getString(ThemeService.storageKey), 'dark');
    expect(await secure.read(key: ThemeService.storageKey), 'light');
  });

  test(
    'a value of the wrong type is dropped and the default applies',
    () async {
      await migrate({
        WakeBuzzStorage.storageKey: 'maybe',
        WindDownReminderStorage.leadKey: 'soon',
      });

      expect(WakeBuzzStorage(settings).enabled.value, isFalse);
      expect(WindDownReminderStorage(settings).leadMin.value, 45);
      expect(await secure.readAll(), isEmpty);
    },
  );

  test('a fresh install has nothing to move', () async {
    await migrate({});

    expect(settings.getBool(settingsMigratedKey), isTrue);
    expect(ThemeService(settings).mode.value, ThemeMode.system);
  });
}
