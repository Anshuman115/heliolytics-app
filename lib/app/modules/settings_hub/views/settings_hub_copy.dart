/// The words the Settings hub draws.
abstract final class SettingsHubCopy {
  static const String title = 'Settings';
  static const String separator = ' · ';

  // Hero: the number of rows that need a fix.
  static const String allSet = 'All set';
  static const String saved = 'Saved';
  static const String fixOne = 'Fix 1';
  static const String tagLive = 'live';
  static const String tagCached = 'cached';

  static String fixes(int count) => count == 1 ? fixOne : '$count to fix';

  static const String subAllSet = 'Four areas, all in sync';
  static const String subBackup = 'Your backup needs a folder';
  static const String subReading = 'Reading your settings';
  static const String subStale = 'Labels may be out of date';

  // Offline banner.
  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved labels';
  static const String retry = 'Retry';

  // Rows.
  static const String preferences = 'Preferences';
  static const String data = 'Data';
  static const String dataValue = 'Backups';
  static const String help = 'Help';
  static const String helpValue = 'Read the dots · FAQ';
  static const String about = 'About';
  static const String versionPrefix = 'v';

  static String aboutValue(String version) =>
      version.isEmpty ? '' : '$versionPrefix$version';

  // Row summaries.
  static const String unitsMetric = 'Metric';
  static const String unitsImperial = 'Imperial';
  static const String time12 = '12 h';
  static const String time24 = '24 h';
  static const String weekMonday = 'Mon';
  static const String weekSunday = 'Sun';
  static const String weekSaturday = 'Sat';

  static String unitsWord(String? value) =>
      value == 'imperial' ? unitsImperial : unitsMetric;

  static String timeWord(String? value) => value == '12h' ? time12 : time24;

  static String weekWord(String? value) => switch (value) {
    'sunday' => weekSunday,
    'saturday' => weekSaturday,
    _ => weekMonday,
  };

  /// The Preferences row's one-line summary, e.g. `Metric · 24 h · Mon`.
  static String preferencesValue({
    String? units,
    String? timeFormat,
    String? weekStart,
  }) => [
    unitsWord(units),
    timeWord(timeFormat),
    weekWord(weekStart),
  ].join(separator);

  // Hand notes, one per state Pen draws.
  static const String noteAllSet = 'all set';
  static const String noteOneFix = 'one to fix';
  static const String noteLoading = 'one moment';
  static const String noteOffline = 'offline';

  static String noteFixes(int count) =>
      count == 1 ? noteOneFix : '$count to fix';
}
