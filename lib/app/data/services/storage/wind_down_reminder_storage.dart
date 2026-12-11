import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The wind down reminder settings kept on the phone: the switch, the lead
/// before lights out, whether the phone and the strap buzz, and the buzz
/// pattern. It starts off with a 45 minute lead, both buzzes on and the
/// Double pattern; the sleep screen edits it.
class WindDownReminderStorage extends GetxService {
  WindDownReminderStorage(this._store);

  final AuthKeyStore _store;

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

  final RxBool _enabled = false.obs;
  final RxInt _leadMin = defaultLeadMin.obs;
  final RxBool _phoneBuzz = true.obs;
  final RxBool _strapBuzz = true.obs;
  final Rx<WindDownPattern> _pattern = defaultPattern.obs;

  /// The switch as stored, reactive for the view that draws the chip.
  RxBool get enabled => _enabled;

  /// How long before lights out the reminder fires.
  RxInt get leadMin => _leadMin;

  /// Whether the phone shows the reminder.
  RxBool get phoneBuzz => _phoneBuzz;

  /// Whether the strap buzzes at the reminder time.
  RxBool get strapBuzz => _strapBuzz;

  /// The buzz pattern the strap plays.
  Rx<WindDownPattern> get pattern => _pattern;

  /// Reads the stored settings once at startup.
  Future<WindDownReminderStorage> init() async {
    _enabled.value = await read();
    _leadMin.value = await readLeadMin();
    _phoneBuzz.value = await readPhoneBuzz();
    _strapBuzz.value = await readStrapBuzz();
    _pattern.value = await readPattern();
    return this;
  }

  /// The stored switch; only the on value counts as on.
  Future<bool> read() async => await _store.read(storageKey) == '1';

  /// Stores the switch and updates the value the chip draws.
  Future<void> setEnabled(bool value) async {
    await _store.write(storageKey, value ? '1' : '0');
    _enabled.value = value;
  }

  /// The stored lead; a missing or unreadable value is the default.
  Future<int> readLeadMin() async {
    final stored = int.tryParse(await _store.read(leadKey) ?? '');
    return stored != null && stored > 0 ? stored : defaultLeadMin;
  }

  Future<void> setLeadMin(int minutes) async {
    await _store.write(leadKey, '$minutes');
    _leadMin.value = minutes;
  }

  /// The stored phone buzz; anything but the on value is off.
  Future<bool> readPhoneBuzz() async =>
      await _store.read(phoneBuzzKey) != '0';

  Future<void> setPhoneBuzz(bool value) async {
    await _store.write(phoneBuzzKey, value ? '1' : '0');
    _phoneBuzz.value = value;
  }

  /// The stored strap buzz; anything but the on value is off.
  Future<bool> readStrapBuzz() async =>
      await _store.read(strapBuzzKey) != '0';

  Future<void> setStrapBuzz(bool value) async {
    await _store.write(strapBuzzKey, value ? '1' : '0');
    _strapBuzz.value = value;
  }

  /// The stored pattern; a missing or unknown name is the default.
  Future<WindDownPattern> readPattern() async =>
      WindDownPattern.tryFromWireName(await _store.read(patternKey)) ??
      defaultPattern;

  Future<void> setPattern(WindDownPattern pattern) async {
    await _store.write(patternKey, pattern.wireName);
    _pattern.value = pattern;
  }
}
