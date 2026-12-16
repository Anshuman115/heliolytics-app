import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/display_prefs.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The units, clock and week start the owner chose on Preferences, held for
/// the whole app.
///
/// The values start from the copy kept on the phone, so a cold start and an
/// offline phone draw the same choices as before. [refresh] reads the profile
/// at start-up, and Preferences calls [apply] after each save. A missing or
/// unknown value is the default: 24 h, metric, Monday.
class DisplayPrefsService extends GetxService {
  DisplayPrefsService(this._store, {ProfileService? profile})
    : _profile = profile,
      units = Rx(
        UnitSystem.fromWire(_store.getString(unitsKey)) ?? UnitSystem.metric,
      ),
      hour24 = RxBool(_store.getString(timeFormatKey) != _twelveHour),
      weekStart = Rx(
        WeekStart.fromWire(_store.getString(weekStartKey)) ?? WeekStart.monday,
      );

  final SettingsStore _store;
  final ProfileService? _profile;

  static const String unitsKey = 'display_units';
  static const String timeFormatKey = 'display_time_format';
  static const String weekStartKey = 'display_week_start';

  static const String _twelveHour = '12h';
  static const String _twentyFourHour = '24h';

  final Rx<UnitSystem> units;

  /// True for the 24 h clock, false for 12 h with am and pm.
  final RxBool hour24;

  final Rx<WeekStart> weekStart;

  /// Moves on every [apply], so a slow start-up read cannot write over a
  /// choice made while it was in flight.
  int _version = 0;

  /// The holder when the app registered one, else null.
  static DisplayPrefsService? get maybe =>
      Get.isRegistered<DisplayPrefsService>()
      ? Get.find<DisplayPrefsService>()
      : null;

  bool get imperial => units.value == UnitSystem.imperial;

  /// Reads the profile and applies its three choices. The phone's saved
  /// profile holds none of them, so it never replaces what the phone keeps.
  /// Every failure is logged and leaves the current choices.
  Future<void> refresh() async {
    final profile = _profile;
    if (profile == null) return;
    final version = _version;
    try {
      final details = await profile.fetchProfile();
      if (profile.showingPhoneCopy.value || version != _version) return;
      await apply(
        units: details.units,
        timeFormat: details.timeFormat,
        weekStart: details.weekStart,
      );
    } catch (error) {
      AppLogger.instance.log(
        'Display preferences read failed',
        tag: 'preferences',
        error: error,
      );
    }
  }

  /// Publishes the three wire values and keeps them on the phone. A null or
  /// unknown value is that choice's default. A failed phone write is logged;
  /// the choice still applies for this run.
  Future<void> apply({
    required String? units,
    required String? timeFormat,
    required String? weekStart,
  }) async {
    _version++;
    final system = UnitSystem.fromWire(units) ?? UnitSystem.metric;
    final twentyFour = timeFormat != _twelveHour;
    final start = WeekStart.fromWire(weekStart) ?? WeekStart.monday;
    this.units.value = system;
    hour24.value = twentyFour;
    this.weekStart.value = start;
    try {
      await _store.set(unitsKey, system.wireName);
      await _store.set(
        timeFormatKey,
        twentyFour ? _twentyFourHour : _twelveHour,
      );
      await _store.set(weekStartKey, start.wireName);
    } catch (error) {
      AppLogger.instance.log(
        'Display preferences copy failed',
        tag: 'preferences',
        error: error,
      );
    }
  }
}
