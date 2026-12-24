import 'package:heliolytics/core/utils/max_hr_source_copy.dart';
import 'package:heliolytics/core/utils/relative_time.dart';
import 'package:heliolytics/data/models/backup_status.dart';
import 'package:heliolytics/data/models/hr_zones.dart';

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

  static const String subAllSet = 'Six areas, all in sync';
  static const String subBackup = 'Your backup needs a folder';
  static const String subReading = 'Reading your settings';
  static const String subAllSetNoData = 'Five areas, all in sync';
  static const String subBackupFailed = 'Your backup needs attention';
  static const String subPreferences = 'Preferences did not load';
  static const String loadFailedTitle = "Couldn't load";
  static const String subStale = 'Labels may be out of date';

  // Offline banner.
  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved labels';
  static const String retry = 'Retry';

  // Rows.
  static const String preferences = 'Preferences';
  static const String heartRateZones = 'Heart-rate zones';
  static const String data = 'Data';
  static const String dataBackedUp = 'Backed up';
  static const String dataFailed = 'Backup failed';
  static const String dataCancelled = 'Backup cancelled';
  static const String dataNotRun = 'Not backed up yet';
  static const String dataNoFolder = 'No folder chosen';
  static const String dataSaved = 'saved';
  static const String dataStale = 'not refreshed';

  /// The Data row's summary, read from the shared backup status
  /// ([BackupStatus.lastKnownOutcome]).
  ///
  /// A good row follows its word with the age; a failed or cancelled row names
  /// the age after a separator. No folder and no run have no age. The offline
  /// page adds `saved` because the labels come from the stored copy. A stale
  /// row keeps the last known run and adds `not refreshed`.
  static String dataValue({
    required BackupStatus? status,
    DateTime? at,
    DateTime? now,
    bool saved = false,
  }) {
    final when = at == null ? null : timeAgo(at, now ?? DateTime.now());
    final String line;
    if (status == null || !status.hasFolder) {
      line = dataNoFolder;
    } else {
      line = switch (status.lastKnownOutcome) {
        BackupOutcome.saved =>
          when == null ? dataBackedUp : '$dataBackedUp $when',
        BackupOutcome.failed ||
        BackupOutcome.unavailable =>
          when == null ? dataFailed : '$dataFailed$separator$when',
        BackupOutcome.cancelled =>
          when == null ? dataCancelled : '$dataCancelled$separator$when',
        BackupOutcome.notRun => dataNotRun,
      };
    }
    final withSaved = saved ? '$line$separator$dataSaved' : line;
    final stale = status?.stale ?? false;
    return stale ? '$withSaved$separator$dataStale' : withSaved;
  }

  /// The Heart-rate zones row's summary, e.g. `Max 185 · manual`.
  static String? heartRateZonesValue(HrZoneProfile? profile) => profile == null
      ? null
      : 'Max ${profile.maxHr}$separator${MaxHrSourceCopy.word(profile.source)}';

  static const String dataDump = 'Data dump';
  static const String dataDumpValue = 'Private strap copy · phone only';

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

  // Hand notes, one per state OpenPencil draws.
  static const String noteAllSet = 'all set';
  static const String noteOneFix = 'one to fix';
  static const String noteLoading = 'one moment';
  static const String noteOffline = 'offline';

  static String noteFixes(int count) =>
      count == 1 ? noteOneFix : '$count to fix';
}
