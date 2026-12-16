import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/app/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

/// The settings key that marks the move out of secure storage as done.
const String settingsMigratedKey = 'settings_moved_from_secure_storage';

/// Keys an older build kept the Cloud API origin and key under, typed in
/// Settings or seeded from a build. They come from `config.json` now, so the
/// migration deletes what is left of them.
const List<String> _obsoleteKeys = [
  'api_base_url',
  'api_key',
  'api_base_url_seed',
  'api_key_seed',
];

enum _Kind { text, flag, number }

/// Every setting that used to live in secure storage as a string, with the
/// type it is stored as now. The strap auth key, the strap address and the
/// saved upload record stay in secure storage and are not listed.
const Map<String, _Kind> _movedKeys = {
  ThemeService.storageKey: _Kind.text,
  NumberStyleStorage.storageKey: _Kind.text,
  BadgeSeenStorage.storageKey: _Kind.text,
  CheckInPendingStorage.storageKey: _Kind.text,
  FeedbackPendingStorage.storageKey: _Kind.text,
  TodayLayoutStorage.pinnedKey: _Kind.text,
  TodayLayoutStorage.hiddenKey: _Kind.text,
  UpdateCheckStorage.dailyKey: _Kind.flag,
  UpdateCheckStorage.lastCheckedKey: _Kind.text,
  UpdateCheckStorage.lastResultKey: _Kind.text,
  WakeBuzzStorage.storageKey: _Kind.flag,
  WakeBuzzStorage.timeKey: _Kind.text,
  WakeBuzzStorage.daysMaskKey: _Kind.text,
  WakeBuzzStorage.patternKey: _Kind.text,
  WakeBuzzStorage.followPlanKey: _Kind.flag,
  WindDownReminderStorage.storageKey: _Kind.flag,
  WindDownReminderStorage.leadKey: _Kind.number,
  WindDownReminderStorage.phoneBuzzKey: _Kind.flag,
  WindDownReminderStorage.strapBuzzKey: _Kind.flag,
  WindDownReminderStorage.patternKey: _Kind.text,
  BackupSettingsStorage.dailyKey: _Kind.flag,
  BackupSettingsStorage.folderKey: _Kind.text,
  BackupSettingsStorage.jobIdKey: _Kind.text,
  AfMonitoringService.storageKey: _Kind.flag,
  bandAlertsEnabledKey: _Kind.flag,
  bandAlertsForwardCallsKey: _Kind.flag,
  bandAlertsCallsOnlyKey: _Kind.flag,
  bandAlertsAllowlistKey: _Kind.text,
  bandAlertsAppPatternsKey: _Kind.text,
  bandAlertsCallPatternKey: _Kind.text,
  userProfileStorageKey: _Kind.text,
  onboardingCompleteStorageKey: _Kind.flag,
  sportHistoryStorageKey: _Kind.text,
  StrapHealthPreferencesStorage.allDayKey: _Kind.flag,
  StrapHealthPreferencesStorage.lowAlertKey: _Kind.number,
  PhoneAlertOptionsService.savedKey: _Kind.text,
  strapNameStorageKey: _Kind.text,
  strapSetupPendingStorageKey: _Kind.flag,
  strapBatteryStorageKey: _Kind.number,
  strapLastFetchStorageKey: _Kind.text,
};

Object? _convert(_Kind kind, String value) => switch (kind) {
  _Kind.text => value,
  _Kind.number => int.tryParse(value),
  _Kind.flag => switch (value.toLowerCase()) {
    '1' || 'true' => true,
    '0' || 'false' => false,
    _ => null,
  },
};

/// Moves the settings an older build kept in [secure] into [settings] and
/// deletes them from [secure], so the owner keeps the choices already made.
/// It runs once; the next starts find [settingsMigratedKey] set and return.
///
/// A value that cannot be read as its type is dropped, which gives the
/// setting its default, as the old reader did. A start that stops partway
/// repeats the move: a key is deleted from [secure] only after it is in
/// [settings]. Once everything has moved, the keys of [_obsoleteKeys] are
/// deleted, so an old typed API key does not stay in the keystore.
Future<void> moveSettingsOutOfSecureStorage({
  required FlutterSecureStorage secure,
  required SettingsStore settings,
}) async {
  if (settings.getBool(settingsMigratedKey) ?? false) return;
  final stored = [...(await secure.readAll()).entries];
  for (final entry in stored) {
    final kind =
        _movedKeys[entry.key] ??
        (entry.key.startsWith(WorkoutSetupStorage.keyPrefix)
            ? _Kind.text
            : null);
    if (kind == null) continue;
    final value = _convert(kind, entry.value);
    if (value != null) await settings.set(entry.key, value);
    await secure.delete(key: entry.key);
  }
  for (final key in _obsoleteKeys) {
    await secure.delete(key: key);
  }
  await settings.set(settingsMigratedKey, true);
}
