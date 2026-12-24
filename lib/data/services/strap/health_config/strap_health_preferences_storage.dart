import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// Saved health choices for the single strap this install uses.
class StrapHealthPreferencesStorage {
  static const allDayKey = 'heliolytics.strap_health.all_day';
  static const lowAlertKey = 'heliolytics.strap_health.low_alert';

  final SettingsStore store;

  const StrapHealthPreferencesStorage(this.store);

  /// A stored low-alert value outside [strapHealthLowAlertChoices] counts as no choice.
  Future<StrapHealthDesiredState> load() async {
    final lowAlert = store.getInt(lowAlertKey);
    return StrapHealthDesiredState(
      allDay: store.getBool(allDayKey),
      lowAlert: strapHealthLowAlertChoices.contains(lowAlert) ? lowAlert : null,
    );
  }

  Future<void> saveAllDay(bool value) =>
      store.set(allDayKey, value);

  Future<void> saveLowAlert(int value) =>
      store.set(lowAlertKey, requireStrapHealthLowAlertChoice(value));

  /// Follows a choice from the strap's own options. One [load] would not
  /// accept leaves nothing saved, so a sync does not undo it.
  Future<void> followLowAlert(int value) =>
      strapHealthLowAlertChoices.contains(value)
      ? saveLowAlert(value)
      : store.remove(lowAlertKey);
}
