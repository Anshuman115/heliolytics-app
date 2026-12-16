import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The wake alarm choice kept on the phone: the switch, the buzz time, the
/// days it repeats, the buzz pattern and whether it follows the sleep plan.
/// It starts off, at 06:30, on no days, with the Rise pattern, following the
/// plan; the sleep screen's Wake buzz row edits it.
///
/// Whether the alarm is on the strap is not a phone setting. That comes from
/// the `strap-wake-alarm` capability.
class WakeBuzzStorage extends GetxService {
  WakeBuzzStorage(this._store)
    : _enabled = RxBool(_store.getBool(storageKey) ?? false),
      _time = RxString(_validTime(_store.getString(timeKey))),
      _daysMask = RxString(_validDaysMask(_store.getString(daysMaskKey))),
      _pattern = Rx(
        WakeBuzzPattern.tryFromWireName(_store.getString(patternKey)) ??
            defaultPattern,
      ),
      _followPlan = RxBool(_store.getBool(followPlanKey) ?? true);

  final SettingsStore _store;

  static const String storageKey = 'wake_buzz';
  static const String timeKey = 'wake_buzz_time';
  static const String daysMaskKey = 'wake_buzz_days_mask';
  static const String patternKey = 'wake_buzz_pattern';
  static const String followPlanKey = 'wake_buzz_follow_plan';

  /// The days a repeat mask carries, Monday first.
  static const int dayCount = 7;

  /// The time the row draws before the user picks one.
  static const String defaultTime = '06:30';

  /// No day repeats before the user picks one.
  static const String noDaysMask = '0000000';

  /// The pattern the row draws before the user picks one.
  static const WakeBuzzPattern defaultPattern = WakeBuzzPattern.rise;

  final RxBool _enabled;
  final RxString _time;
  final RxString _daysMask;
  final Rx<WakeBuzzPattern> _pattern;
  final RxBool _followPlan;

  /// The switch as stored, reactive for the view that draws it.
  RxBool get enabled => _enabled;

  /// The buzz time, local `HH:MM`; a missing or unreadable stored time is
  /// the default.
  RxString get time => _time;

  /// The days the alarm repeats, Monday first, as seven flags; anything but
  /// seven flags is no day.
  RxString get daysMask => _daysMask;

  /// The buzz pattern the strap plays; a missing or unknown name is the
  /// default.
  Rx<WakeBuzzPattern> get pattern => _pattern;

  /// Whether the alarm takes its time and days from the sleep plan.
  RxBool get followPlan => _followPlan;

  /// Stores the switch and updates the value the row draws.
  Future<void> setEnabled(bool value) =>
      _store.setRx(_enabled, storageKey, value);

  Future<void> setTime(String value) => _store.setRx(_time, timeKey, value);

  Future<void> setDaysMask(String value) =>
      _store.setRx(_daysMask, daysMaskKey, value);

  Future<void> setPattern(WakeBuzzPattern value) async {
    await _store.set(patternKey, value.wireName);
    _pattern.value = value;
  }

  Future<void> setFollowPlan(bool value) =>
      _store.setRx(_followPlan, followPlanKey, value);

  static String _validTime(String? stored) =>
      _isClock(stored) ? stored! : defaultTime;

  static String _validDaysMask(String? stored) =>
      _isDaysMask(stored) ? stored! : noDaysMask;

  static bool _isClock(String? value) {
    if (value == null) return false;
    final parts = value.split(':');
    if (parts.length != 2 || parts[0].length != 2 || parts[1].length != 2) {
      return false;
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return false;
    return hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59;
  }

  static bool _isDaysMask(String? value) =>
      value != null &&
      value.length == dayCount &&
      value.split('').every((flag) => flag == '0' || flag == '1');
}
