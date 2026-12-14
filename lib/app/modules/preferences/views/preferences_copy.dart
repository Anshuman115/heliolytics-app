import 'package:flutter/material.dart' show ThemeMode;

/// The words the Preferences screen draws.
abstract final class PreferencesCopy {
  static const String title = 'Preferences';
  static const String separator = ' · ';
  static const String dash = '—';

  // The three groups.
  static const String unitsCaption = 'UNITS';
  static const String timeCaption = 'TIME';
  static const String weekCaption = 'WEEK STARTS';
  static const String weekStartChip = 'week start';

  static const String metric = 'Metric';
  static const String imperial = 'Imperial';
  static const String time24 = '24 h';
  static const String time12 = '12 h';
  static const String weekMonday = 'Mon';
  static const String weekSunday = 'Sun';
  static const String weekSaturday = 'Sat';
  static const String weekFriday = 'Fri';
  static const String weekMondayFull = 'Monday';
  static const String weekSundayFull = 'Sunday';
  static const String weekSaturdayFull = 'Saturday';

  static String unitsWord(bool imperial) =>
      imperial ? PreferencesCopy.imperial : metric;

  static String timeClock(bool hour24) =>
      hour24 ? '24-hour clock' : '12-hour clock';

  static String weekRange(String start, String end) =>
      'Weeks run $start to $end';

  /// The last weekday the chosen week start runs to.
  static String weekEnd(String start) => switch (start) {
    'sunday' => weekSaturday,
    'saturday' => weekFriday,
    _ => weekSunday,
  };

  static String weekShort(String value) => switch (value) {
    'sunday' => weekSunday,
    'saturday' => weekSaturday,
    _ => weekMonday,
  };

  static String weekFull(String value) => switch (value) {
    'sunday' => weekSundayFull,
    'saturday' => weekSaturdayFull,
    _ => weekMondayFull,
  };

  /// The hero's sub for the TIME section: the clock label and, when the plan
  /// has one, today's wake time.
  static String timeSub({required bool hour24, required String? wake}) =>
      wake == null || wake == dash
      ? timeClock(hour24)
      : '${timeClock(hour24)}${separator}wake $wake';

  // The rows under the choices.
  static const String appearance = 'Appearance';
  static const String profileExtras = 'Profile extras';
  static const String profileExtrasValue = 'Activity level · sleep need';

  static const String plain = 'Plain';
  static const String dots = 'Dots';
  static const String auto = 'Auto';
  static const String light = 'Light';
  static const String dark = 'Dark';

  static String numbersWord(bool dots) => dots ? PreferencesCopy.dots : plain;

  static String themeWord(ThemeMode mode) => switch (mode) {
    ThemeMode.light => light,
    ThemeMode.dark => dark,
    ThemeMode.system => auto,
  };

  static String appearanceValue({
    required bool dots,
    required ThemeMode theme,
  }) => '${numbersWord(dots)} numbers$separator${themeWord(theme)}';

  // Save reports.
  static const String notSaved = 'Not saved yet';
  static const String savedToast = 'Saved';
  static const String failedTitle = "Couldn't save";
  static const String failedSub = "Cloud didn't answer";
  static const String retry = 'Retry';
  static const String reading = 'Reading your choices';

  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String caption = 'PREFERENCES';
  static const String notLoaded = 'Not loaded';
  static const String loadFailed = "Preferences didn't load.";
  static const String tryAgain = 'Try again';
}
