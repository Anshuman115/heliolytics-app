import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// Saved health choices for the single strap this install uses.
class StrapHealthPreferencesStorage {
  static const _allDayKey = 'heliolytics.strap_health.all_day';
  static const _lowAlertKey = 'heliolytics.strap_health.low_alert';

  final AuthKeyStore store;

  const StrapHealthPreferencesStorage(this.store);

  /// A stored low-alert value outside [strapHealthLowAlertChoices] counts as no choice.
  Future<StrapHealthDesiredState> load() async {
    final allDay = await store.read(_allDayKey);
    final lowAlert = int.tryParse(await store.read(_lowAlertKey) ?? '');
    return StrapHealthDesiredState(
      allDay: allDay == null ? null : allDay == '1',
      lowAlert: strapHealthLowAlertChoices.contains(lowAlert) ? lowAlert : null,
    );
  }

  Future<void> saveAllDay(bool value) =>
      store.write(_allDayKey, value ? '1' : '0');

  Future<void> saveLowAlert(int value) =>
      store.write(_lowAlertKey, '${requireStrapHealthLowAlertChoice(value)}');
}

final strapHealthPreferencesStorageProvider =
    Provider<StrapHealthPreferencesStorage>((ref) {
      return StrapHealthPreferencesStorage(ref.watch(authKeyStoreProvider));
    });
