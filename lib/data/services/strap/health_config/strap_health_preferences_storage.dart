import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// Saved health choices for the single strap this install uses.
class StrapHealthPreferencesStorage {
  static const allDayKey = 'heliolytics.strap_health.all_day';
  static const lowAlertKey = 'heliolytics.strap_health.low_alert';

  final SettingsStore store;

  const StrapHealthPreferencesStorage(this.store);

  Future<StrapHealthDesiredState> load() async => StrapHealthDesiredState(
    allDay: store.getBool(allDayKey),
    lowAlert: store.getInt(lowAlertKey),
  );

  Future<void> saveAllDay(bool value) =>
      store.set(allDayKey, value);

  Future<void> saveLowAlert(int value) => store.set(lowAlertKey, value);

  /// Follows a choice made from the strap's own options, so a sync does not
  /// undo it.
  Future<void> followLowAlert(int value) => saveLowAlert(value);
}
