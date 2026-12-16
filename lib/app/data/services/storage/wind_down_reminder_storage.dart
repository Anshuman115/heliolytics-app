import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The wind down reminder settings kept on the phone: the switch, the lead
/// before lights out, whether the phone and the strap buzz, and the buzz
/// pattern. It starts off with a 45 minute lead, both buzzes on and the
/// Double pattern; the sleep screen edits it.
class WindDownReminderStorage extends GetxService {
  WindDownReminderStorage(this._store)
    : _enabled = RxBool(_store.getBool(storageKey) ?? false),
      _leadMin = RxInt(_validLead(_store.getInt(leadKey))),
      _phoneBuzz = RxBool(_store.getBool(phoneBuzzKey) ?? true),
      _strapBuzz = RxBool(_store.getBool(strapBuzzKey) ?? true),
      _pattern = Rx(
        WindDownPattern.tryFromWireName(_store.getString(patternKey)) ??
            defaultPattern,
      );

  final SettingsStore _store;

  static const String storageKey = 'wind_down_reminder';
  static const String leadKey = 'wind_down_reminder_lead_min';
  static const String phoneBuzzKey = 'wind_down_reminder_phone_buzz';
  static const String strapBuzzKey = 'wind_down_reminder_strap_buzz';
  static const String patternKey = 'wind_down_reminder_pattern';

  /// The leads the screen draws, in minutes before lights out.
  static const List<int> leadOptionsMin = [15, 30, 45, 60];

  /// The lead the screen draws before the user picks one.
  static const int defaultLeadMin = 45;

  /// The pattern the screen draws before the user picks one.
  static const WindDownPattern defaultPattern = WindDownPattern.double;

  final RxBool _enabled;
  final RxInt _leadMin;
  final RxBool _phoneBuzz;
  final RxBool _strapBuzz;
  final Rx<WindDownPattern> _pattern;

  /// The switch as stored, reactive for the view that draws the chip.
  RxBool get enabled => _enabled;

  /// How long before lights out the reminder fires; a missing or unreadable
  /// stored lead is the default.
  RxInt get leadMin => _leadMin;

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

  Future<void> setLeadMin(int minutes) =>
      _store.setRx(_leadMin, leadKey, minutes);

  Future<void> setPhoneBuzz(bool value) =>
      _store.setRx(_phoneBuzz, phoneBuzzKey, value);

  Future<void> setStrapBuzz(bool value) =>
      _store.setRx(_strapBuzz, strapBuzzKey, value);

  Future<void> setPattern(WindDownPattern value) async {
    await _store.set(patternKey, value.wireName);
    _pattern.value = value;
  }

  static int _validLead(int? stored) =>
      stored != null && stored > 0 ? stored : defaultLeadMin;
}
