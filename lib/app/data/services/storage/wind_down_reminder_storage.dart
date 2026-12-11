import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The wind-down reminder switch kept on the phone. It is off until the user
/// turns it on; the Today SLEEP DEBT chip reads it and ticket 058 adds the
/// screen, lead and buzz options that edit it.
class WindDownReminderStorage extends GetxService {
  WindDownReminderStorage(this._store);

  final AuthKeyStore _store;

  static const String storageKey = 'wind_down_reminder';

  final RxBool _enabled = false.obs;

  /// The switch as stored, reactive for the view that draws the chip.
  RxBool get enabled => _enabled;

  /// Reads the stored switch once at startup.
  Future<WindDownReminderStorage> init() async {
    _enabled.value = await read();
    return this;
  }

  /// The stored switch; only the on value counts as on.
  Future<bool> read() async => await _store.read(storageKey) == '1';

  /// Stores the switch and updates the value the chip draws.
  Future<void> setEnabled(bool value) async {
    await _store.write(storageKey, value ? '1' : '0');
    _enabled.value = value;
  }
}
