import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/unit_formatters.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/display_prefs.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/number_style.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/data/services/storage/theme_service.dart';

/// The Preferences states OpenPencil draws, in priority order.
enum PreferencesPageState {
  loading,

  /// The profile read failed, or the phone cannot reach the server and holds
  /// no saved copy: only the card with Try again.
  loadFailed,

  /// The phone shows its saved copy; Save waits.
  offline,
  unitsMetric,
  unitsImperial,
  timeFormat,
  weekStart,
  saved,
  saveFailed,
}

/// Which section's chips the hero describes.
enum PreferencesSection { units, timeFormat, weekStart }

/// What the last save reported.
enum PreferencesSaveStatus { idle, saving, saved, failed }

/// You & settings › Preferences: the units, clock and week start chips, their
/// previews and the save back to the profile.
///
/// The page state priority is: load failed, saved (the transient report of a
/// save), save failed (Retry offered), loading, offline, then the draft's
/// section. The section follows the chip the user last tapped, and starts on
/// UNITS.
class PreferencesController extends GetxController {
  PreferencesController({
    required ProfileService profile,
    required ConnectivityState connectivity,
    required HealthMetricsService metrics,
    required DailyMetricsService daily,
    required SleepService sleep,
    required NumberStyleStorage numberStyle,
    required ThemeService theme,
    required DisplayPrefsService display,
    DateTime Function()? now,
    String Function()? today,
  }) : _profile = profile,
       _connectivity = connectivity,
       _metrics = metrics,
       _daily = daily,
       _sleep = sleep,
       _numberStyle = numberStyle,
       _theme = theme,
       _display = display,
       _now = now ?? DateTime.now,
       _today = today ?? todayDayKey;

  /// The days the WEEK STARTS strip draws, OpenPencil's one-week window.
  static const int weekLength = 7;

  /// The units the chips offer, in frame order.
  static const List<String> unitOptions = ['metric', 'imperial'];

  /// The clock formats the chips offer. `24h` comes first, as OpenPencil draws it.
  static const List<String> timeFormatOptions = ['24h', '12h'];

  /// The week starts the chips offer, Monday first.
  static const List<String> weekStartOptions = ['monday', 'sunday', 'saturday'];

  final ProfileService _profile;
  final ConnectivityState _connectivity;
  final HealthMetricsService _metrics;
  final DailyMetricsService _daily;
  final SleepService _sleep;
  final NumberStyleStorage _numberStyle;
  final ThemeService _theme;
  final DisplayPrefsService _display;
  final DateTime Function() _now;
  final String Function() _today;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;

  /// True when the loaded choices are the saved copy, because the phone could
  /// not reach the server. Taken from the profile read that filled them.
  final RxBool offline = false.obs;
  final Rx<PreferencesSaveStatus> saveStatus = PreferencesSaveStatus.idle.obs;

  /// The draft the chips edit; Save sends exactly these three values.
  final RxString units = unitOptions.first.obs;
  final RxString timeFormat = timeFormatOptions.first.obs;
  final RxString weekStart = weekStartOptions.first.obs;

  final Rx<PreferencesSection> section = PreferencesSection.units.obs;

  /// The error the last failed save reported, with the server's code and
  /// message; null after any other outcome.
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  /// Moves on every [load], so a slow earlier profile read cannot write over
  /// a newer one.
  int _loadGeneration = 0;

  /// Moves on every [save] and every [load], so a save reply from before a
  /// reload cannot report over the new page.
  int _saveGeneration = 0;

  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();
  final Rxn<DistanceDay> distance = Rxn<DistanceDay>();
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();

  /// The last week's daily summaries, read for the WEEK STARTS strip.
  final RxList<DayMetric> weekHistory = <DayMetric>[].obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile choices, today's distance and the plan's wake time.
  ///
  /// Only the profile decides whether the choices loaded; the distance and
  /// the plan fill their previews and log a failure without failing the
  /// screen. A failed profile read shows no choices, only the card with Try
  /// again.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    _saveGeneration++;
    loadStatus.value = LoadStatus.loading;
    offline.value = false;
    saveStatus.value = PreferencesSaveStatus.idle;
    saveError.value = null;
    await Future.wait([
      _readProfile(generation),
      _readDistance(),
      _readPlan(),
      _readWeek(),
    ]);
  }

  Future<void> _readProfile(int generation) async {
    try {
      final details = await _profile.fetchProfile();
      if (generation != _loadGeneration) return;
      if (_profile.showingPhoneCopy.value) {
        // The phone copy holds no choices of its own, so there is no saved
        // copy of these fields to show.
        loadStatus.value = LoadStatus.failed;
        AppLogger.instance.log(
          'Preferences load failed: only the phone profile is saved',
          tag: 'preferences',
        );
        return;
      }
      profile.value = details;
      units.value = _known(details.units, unitOptions) ?? unitOptions.first;
      timeFormat.value =
          _known(details.timeFormat, timeFormatOptions) ??
          timeFormatOptions.first;
      weekStart.value =
          _known(details.weekStart, weekStartOptions) ?? weekStartOptions.first;
      offline.value = _connectivity.offline.value;
      loadStatus.value = LoadStatus.ready;
      await _display.apply(
        units: units.value,
        timeFormat: timeFormat.value,
        weekStart: weekStart.value,
      );
    } on ApiException catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Preferences load failed',
        tag: 'preferences',
        error: error,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Preferences load failed',
        tag: 'preferences',
        error: error,
      );
    }
  }

  Future<void> _readDistance() async {
    try {
      distance.value = await _metrics.fetchDistance(_today());
    } catch (error) {
      AppLogger.instance.log(
        'Preferences distance failed',
        tag: 'preferences',
        error: error,
      );
    }
  }

  Future<void> _readPlan() async {
    try {
      plan.value = await _sleep.fetchPlan();
    } catch (error) {
      AppLogger.instance.log(
        'Preferences plan failed',
        tag: 'preferences',
        error: error,
      );
    }
  }

  Future<void> _readWeek() async {
    try {
      weekHistory.assignAll(
        await _daily.fetchRange(
          from: shiftDayKey(_today(), -(weekLength - 1)),
          to: _today(),
        ),
      );
    } catch (error) {
      AppLogger.instance.log(
        'Preferences week failed',
        tag: 'preferences',
        error: error,
      );
    }
  }

  /// The seven day keys of the draft week that holds today, starting at the
  /// draft week start. Future days are included with no summary.
  List<String> get weekDayKeys {
    final today = _today();
    final int shift;
    try {
      shift = _daysSinceStart(dayKeyToDate(today).weekday);
    } on FormatException {
      return const [];
    }
    final keys = <String>[];
    var key = shiftDayKey(today, -shift);
    for (var i = 0; i < weekLength; i++) {
      keys.add(key);
      key = shiftDayKey(key, 1);
    }
    return keys;
  }

  /// Today's position in [weekDayKeys], or -1 when the key cannot be read.
  int get weekTodayIndex => weekDayKeys.indexOf(_today());

  /// The readiness band the strip fills for [dayKey], or null when the day is
  /// in the future or has no reading.
  ReadinessBand? bandFor(String dayKey) {
    for (final day in weekHistory) {
      if (day.dayKey == dayKey) return day.readinessBand;
    }
    return null;
  }

  /// The page state OpenPencil names, in a fixed priority order: the failed load,
  /// the save report, the load in flight, the saved copy, then the section
  /// the chips last changed.
  PreferencesPageState get pageState {
    if (loadFailed) return PreferencesPageState.loadFailed;
    if (saveStatus.value == PreferencesSaveStatus.saved) {
      return PreferencesPageState.saved;
    }
    if (saveStatus.value == PreferencesSaveStatus.failed) {
      return PreferencesPageState.saveFailed;
    }
    if (loadStatus.value == LoadStatus.loading) {
      return PreferencesPageState.loading;
    }
    if (offline.value) return PreferencesPageState.offline;
    return switch (section.value) {
      PreferencesSection.units =>
        imperial
            ? PreferencesPageState.unitsImperial
            : PreferencesPageState.unitsMetric,
      PreferencesSection.timeFormat => PreferencesPageState.timeFormat,
      PreferencesSection.weekStart => PreferencesPageState.weekStart,
    };
  }

  bool get imperial => units.value == 'imperial';

  bool get hour24 => timeFormat.value != '12h';

  bool get saving => saveStatus.value == PreferencesSaveStatus.saving;

  /// True when the profile read failed and no choices are shown.
  bool get loadFailed => loadStatus.value == LoadStatus.failed;

  /// Save is offered after a load, never twice at once and never while the
  /// choices are the saved copy.
  bool get canSave =>
      loadStatus.value == LoadStatus.ready && !offline.value && !saving;

  /// The style the Appearance row summarises; the choice itself is edited on
  /// the Appearance screen.
  NumberStyle get numberStyle => _numberStyle.style.value;

  /// The theme the Appearance row summarises.
  ThemeMode get themeMode => _theme.mode.value;

  /// The UNITS section's line: `cm · kg · km` or `ft · lb · mi`.
  String get unitsSummaryLine => unitsSummary(imperial: imperial);

  /// The hero's preview of the profile in the draft units, such as
  /// `178 cm · 72 kg · 4.2 km`. Missing values and a missing distance leave
  /// their part out.
  String get unitsPreview {
    final parts = [
      formatHeight(profile.value?.heightCm, imperial: imperial),
      formatWeight(profile.value?.weightKg, imperial: imperial),
      formatDistance(distance.value?.totalM, imperial: imperial),
    ].where((part) => part != '—');
    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  /// The phone clock now in the draft format: `22:58` or `10:58 pm`.
  String get clockPreview => formatClock(_now(), hour24: hour24);

  /// The plan's wake time for today's day type, or null without a plan.
  String? get wakeTime {
    final plan = this.plan.value;
    if (plan == null) return null;
    final DateTime day;
    try {
      day = dayKeyToDate(_today());
    } on FormatException {
      return plan.wakeWeekday;
    }
    return day.weekday >= DateTime.saturday
        ? plan.wakeWeekend
        : plan.wakeWeekday;
  }

  /// The plan's wake time in the draft format: `6:44 am` or `06:44`.
  String get wakePreview => formatPlanClock(wakeTime, hour24: hour24);

  void selectUnits(String value) {
    final known = _known(value, unitOptions);
    if (known == null || offline.value) return;
    final changed = units.value != known;
    units.value = known;
    section.value = PreferencesSection.units;
    _afterChoice(changed);
  }

  void selectTimeFormat(String value) {
    final known = _known(value, timeFormatOptions);
    if (known == null || offline.value) return;
    final changed = timeFormat.value != known;
    timeFormat.value = known;
    section.value = PreferencesSection.timeFormat;
    _afterChoice(changed);
  }

  void selectWeekStart(String value) {
    final known = _known(value, weekStartOptions);
    if (known == null || offline.value) return;
    final changed = weekStart.value != known;
    weekStart.value = known;
    section.value = PreferencesSection.weekStart;
    _afterChoice(changed);
  }

  void _afterChoice(bool changed) {
    _clearSaveStatus();
    if (!changed) return;
    AppHaptics.selection();
    unawaited(save());
  }

  /// Sends the draft to the profile. A failure keeps the draft as it is and
  /// offers [retry]. A choice made while a save is in flight is sent when that
  /// save ends, so the latest draft always reaches the server last.
  Future<void> save() async {
    if (!canSave) return;
    final generation = ++_saveGeneration;
    saveError.value = null;
    while (generation == _saveGeneration) {
      saveStatus.value = PreferencesSaveStatus.saving;
      final sentUnits = units.value;
      final sentTimeFormat = timeFormat.value;
      final sentWeekStart = weekStart.value;
      try {
        await _profile.submitPreferences(
          units: sentUnits,
          timeFormat: sentTimeFormat,
          weekStart: sentWeekStart,
        );
      } catch (error) {
        if (generation != _saveGeneration) return;
        final changed =
            units.value != sentUnits ||
            timeFormat.value != sentTimeFormat ||
            weekStart.value != sentWeekStart;
        if (changed) continue;
        AppLogger.instance.log(
          'Preferences save failed',
          tag: 'preferences',
          error: error,
        );
        saveError.value = error is ApiException ? error : null;
        saveStatus.value = PreferencesSaveStatus.failed;
        return;
      }
      await _display.apply(
        units: sentUnits,
        timeFormat: sentTimeFormat,
        weekStart: sentWeekStart,
      );
      if (generation != _saveGeneration) return;
      final changed =
          units.value != sentUnits ||
          timeFormat.value != sentTimeFormat ||
          weekStart.value != sentWeekStart;
      if (changed) continue;
      saveStatus.value = PreferencesSaveStatus.saved;
      return;
    }
  }

  /// Re-sends the kept draft after a failed save.
  Future<void> retry() async {
    if (saveStatus.value != PreferencesSaveStatus.failed) return;
    await save();
  }

  void _clearSaveStatus() {
    if (saveStatus.value != PreferencesSaveStatus.saving) {
      saveStatus.value = PreferencesSaveStatus.idle;
    }
  }

  /// Days from the draft week start to [weekday].
  int _daysSinceStart(int weekday) => daysSinceWeekStart(
    weekday,
    (WeekStart.fromWire(weekStart.value) ?? WeekStart.monday).weekday,
  );

  static String? _known(String? value, List<String> options) =>
      options.contains(value) ? value : null;
}
