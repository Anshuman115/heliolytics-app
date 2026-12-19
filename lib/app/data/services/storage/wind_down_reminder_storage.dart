import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The strap alarm the wind down reminder wrote, as it was written: the slot
/// and what it was set to. A slot whose alarm no longer reads this way is not
/// ours to change.
class WindDownStrapAlarm {
  const WindDownStrapAlarm({
    required this.index,
    required this.hour,
    required this.minute,
    required this.repeatMask,
  });

  final int index;
  final int hour;
  final int minute;
  final int repeatMask;

  /// The stored form, `index,hour,minute,mask`.
  String get encoded => '$index,$hour,$minute,$repeatMask';

  /// The record stored as [text], or null when it is none.
  static WindDownStrapAlarm? tryParse(String? text) {
    final parts = text?.split(',').map(int.tryParse).toList();
    if (parts == null || parts.length != 4 || parts.contains(null)) return null;
    return WindDownStrapAlarm(
      index: parts[0]!,
      hour: parts[1]!,
      minute: parts[2]!,
      repeatMask: parts[3]!,
    );
  }

  /// True when the slot's alarm still has the time and days written.
  bool sameSchedule(int hour, int minute, int repeatMask) =>
      this.hour == hour &&
      this.minute == minute &&
      this.repeatMask == repeatMask;
}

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
      ),
      _strapAlarm = Rxn(
        WindDownStrapAlarm.tryParse(_store.getString(strapAlarmKey)),
      );

  final SettingsStore _store;

  static const String storageKey = 'wind_down_reminder';
  static const String phoneBuzzKey = 'wind_down_reminder_phone_buzz';
  static const String strapBuzzKey = 'wind_down_reminder_strap_buzz';
  static const String patternKey = 'wind_down_reminder_pattern';
  static const String strapAlarmKey = 'wind_down_reminder_strap_alarm';

  /// The pattern the screen draws before the user picks one.
  static const WindDownPattern defaultPattern = WindDownPattern.twoShort;

  final RxBool _enabled;
  final RxBool _phoneBuzz;
  final RxBool _strapBuzz;
  final Rx<WindDownPattern> _pattern;
  final Rxn<WindDownStrapAlarm> _strapAlarm;

  /// The switch as stored, reactive for the view that draws the chip.
  RxBool get enabled => _enabled;

  /// Whether the phone shows the reminder.
  RxBool get phoneBuzz => _phoneBuzz;

  /// Whether the strap buzzes at the reminder time.
  RxBool get strapBuzz => _strapBuzz;

  /// The buzz pattern the strap plays; a missing or unknown name is the
  /// default.
  Rx<WindDownPattern> get pattern => _pattern;

  /// The strap alarm the reminder wrote and so remembers; null when it holds
  /// none.
  Rxn<WindDownStrapAlarm> get strapAlarm => _strapAlarm;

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

  /// Remembers the strap alarm the reminder wrote; null forgets it.
  Future<void> setStrapAlarm(WindDownStrapAlarm? value) async {
    await _store.set(strapAlarmKey, value?.encoded);
    _strapAlarm.value = value;
  }
}
