import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The wake alarm choice kept on the phone: the switch, the buzz time, the
/// days it repeats, the buzz pattern and whether it follows the sleep plan.
/// It starts off, at 06:30, on no days, with the Rise pattern, following the
/// plan; the sleep screen's Wake buzz row edits it.
///
/// Whether the alarm is on the strap is not a phone setting. That comes from
/// the `strap-wake-alarm` capability.
class WakeBuzzStorage extends GetxService {
  WakeBuzzStorage(this._store);

  final AuthKeyStore _store;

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

  final RxBool _enabled = false.obs;
  final RxString _time = defaultTime.obs;
  final RxString _daysMask = noDaysMask.obs;
  final Rx<WakeBuzzPattern> _pattern = defaultPattern.obs;
  final RxBool _followPlan = true.obs;

  /// The switch as stored, reactive for the view that draws it.
  RxBool get enabled => _enabled;

  /// The buzz time, local `HH:MM`.
  RxString get time => _time;

  /// The days the alarm repeats, Monday first, as seven flags.
  RxString get daysMask => _daysMask;

  /// The buzz pattern the strap plays.
  Rx<WakeBuzzPattern> get pattern => _pattern;

  /// Whether the alarm takes its time and days from the sleep plan.
  RxBool get followPlan => _followPlan;

  /// Reads the stored settings once at startup.
  Future<WakeBuzzStorage> init() async {
    _enabled.value = await read();
    _time.value = await readTime();
    _daysMask.value = await readDaysMask();
    _pattern.value = await readPattern();
    _followPlan.value = await readFollowPlan();
    return this;
  }

  /// The stored switch; only the on value counts as on.
  Future<bool> read() async => await _store.read(storageKey) == '1';

  /// Stores the switch and updates the value the row draws.
  Future<void> setEnabled(bool value) async {
    await _store.write(storageKey, value ? '1' : '0');
    _enabled.value = value;
  }

  /// The stored time; a missing or unreadable clock time is the default.
  Future<String> readTime() async {
    final stored = await _store.read(timeKey);
    return _isClock(stored) ? stored! : defaultTime;
  }

  Future<void> setTime(String value) async {
    await _store.write(timeKey, value);
    _time.value = value;
  }

  /// The stored repeat mask; anything but seven flags is no day.
  Future<String> readDaysMask() async {
    final stored = await _store.read(daysMaskKey);
    return _isDaysMask(stored) ? stored! : noDaysMask;
  }

  Future<void> setDaysMask(String value) async {
    await _store.write(daysMaskKey, value);
    _daysMask.value = value;
  }

  /// The stored pattern; a missing or unknown name is the default.
  Future<WakeBuzzPattern> readPattern() async =>
      WakeBuzzPattern.tryFromWireName(await _store.read(patternKey)) ??
      defaultPattern;

  Future<void> setPattern(WakeBuzzPattern pattern) async {
    await _store.write(patternKey, pattern.wireName);
    _pattern.value = pattern;
  }

  /// The stored follow plan choice; anything but the off value is on.
  Future<bool> readFollowPlan() async =>
      await _store.read(followPlanKey) != '0';

  Future<void> setFollowPlan(bool value) async {
    await _store.write(followPlanKey, value ? '1' : '0');
    _followPlan.value = value;
  }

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
