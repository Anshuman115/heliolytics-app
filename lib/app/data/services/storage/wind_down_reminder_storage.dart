import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The wind down reminder settings kept on the phone: the switch, whether
/// the phone and the strap buzz, and the buzz pattern. It starts off with
/// both buzzes on and the Two short pattern; the sleep screen edits it. The
/// lead before lights out lives on the server's sleep plan.
class WindDownReminderStorage extends GetxService {
  WindDownReminderStorage(this._store)
    : _enabled = RxBool(_store.getBool(storageKey) ?? false),
      _phoneBuzz = RxBool(_store.getBool(phoneBuzzKey) ?? true),
      _strapBuzz = RxBool(_store.getBool(strapBuzzKey) ?? true),
      _pattern = Rx(
        WindDownPattern.tryFromWireName(_store.getString(patternKey)) ??
            defaultPattern,
      );

  final SettingsStore _store;

  static const String storageKey = 'wind_down_reminder';
  static const String phoneBuzzKey = 'wind_down_reminder_phone_buzz';
  static const String strapBuzzKey = 'wind_down_reminder_strap_buzz';
  static const String patternKey = 'wind_down_reminder_pattern';

  /// The pattern the screen draws before the user picks one.
  static const WindDownPattern defaultPattern = WindDownPattern.twoShort;

  final RxBool _enabled;
  final RxBool _phoneBuzz;
  final RxBool _strapBuzz;
  final Rx<WindDownPattern> _pattern;

  /// The switch as stored, reactive for the view that draws the chip.
  RxBool get enabled => _enabled;

  /// Whether the phone shows the reminder.
  RxBool get phoneBuzz => _phoneBuzz;

  /// Whether the strap buzzes at the reminder time.
  RxBool get strapBuzz => _strapBuzz;

  /// The buzz pattern the strap plays; a missing or unknown name is the
  /// default.
  Rx<WindDownPattern> get pattern => _pattern;

  /// Stores the switch and updates the value the chip draws.
  Future<void> setEnabled(bool value) =>
      _store.setRx(_enabled, storageKey, value);

  Future<void> setPhoneBuzz(bool value) =>
      _store.setRx(_phoneBuzz, phoneBuzzKey, value);

  Future<void> setStrapBuzz(bool value) =>
      _store.setRx(_strapBuzz, strapBuzzKey, value);

  Future<void> setPattern(WindDownPattern value) async {
    await _store.set(patternKey, value.wireName);
    _pattern.value = value;
  }
}
