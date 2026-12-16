import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/relative_time.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';

/// The words the Backup screen and the restore pages put around their numbers.
abstract final class BackupCopy {
  static const String title = 'Backup';
  static const String restoreTitle = 'Restore';
  static const String separator = ' \u00b7 ';
  static const String dash = '\u2014';

  // Hero words.
  static const String on = 'On';
  static const String off = 'Off';
  static const String done = 'Done';
  static const String failed = 'Failed';
  static const String waiting = 'Waiting';

  // Hero chips.
  static const String backingUp = 'backing up';
  static const String noCopyYet = 'no copy yet';
  static const String copies = 'copies';
  static const String restoredChip = 'restored';
  static const String readyChip = 'ready to save';

  // The daily card.
  static const String dailyTitle = 'Daily backup';
  static const String dailySub = 'While charging';
  static const String folder = 'Folder';
  static const String notSet = 'Not set';
  static const String change = 'Change';
  static const String pick = 'Pick';

  // The folder sheet.
  static const String pickAFolder = 'PICK A FOLDER';
  static const String useThisFolder = 'Use this folder';
  static const String documents = 'Documents';
  static const String heliolytics = 'Heliolytics';
  static const String downloads = 'Downloads';
  static const String newFolder = 'New folder';

  // The 30-day card.
  static const String last30Days = 'LAST 30 DAYS';
  static const String packing = 'PACKING';
  static const String filledIn = 'FILLED IN';
  static const String noneYet = 'None yet';
  static const String saved = 'Saved';
  static const String missed = 'Missed';
  static const String none = 'None';

  // The day dots' spoken meaning.
  static const String dotSaved = 'Copy saved';
  static const String dotMissed = 'Copy missed';
  static const String dotNone = 'No schedule';
  static const String dotPending = 'Packing';
  static const String dotToday = 'Today';

  // Buttons.
  static const String backUpNow = 'Back up now';
  static const String restore = 'Restore';
  static const String saveCopy = 'Save a copy';
  static const String doneButton = 'Done';
  static const String turnOn = 'Turn on';
  static const String cancel = 'Cancel';
  static const String pickAFolderButton = 'Pick a folder';
  static const String retry = 'Retry';

  // Standing notes.
  static const String chargingNote = 'plugged in is best';
  static const String restoreBody =
      "Fills in what's missing. Nothing is deleted.";

  // Banners.
  static const String bannerFailed = 'Last backup failed';
  static const String bannerOffline = "You're offline";
  static const String bannerOfflineSub = 'Backup waits for a link';
  static const String bannerAction = 'That did not work';

  // Failed actions, for the banner's reason line.
  static const String actionFolder = 'Could not pick the folder';
  static const String actionDaily = 'Could not change the daily copy';
  static const String actionSaveCopy = 'Could not save the copy';
  static const String actionRollback = 'The schedule is unchanged';
  static const String actionUnavailable =
      'Not available on this phone yet';

  // Hero subs.
  static const String subPickWhere = 'Pick where copies go';
  static const String subOnThisPhone = 'On this phone';
  static const String subFirstUse = 'A daily zip in a folder you pick';
  static const String subPickAgain = 'Pick a folder again';

  // Restore rows and results.
  static const String fromFile = 'From a file\u2026';
  static const String records = 'RECORDS';
  static const String settings = 'SETTINGS';
  static const String skipped = 'SKIPPED';

  // Toasts.
  static const String toastBackedUp = 'Backed up';
  static const String toastRestored = 'Restored';

  /// The daily run's chip, such as `daily 03:00`.
  static String dailyChip(int hour) => 'daily ${_hour(hour)}';

  /// The next run's chip, such as `next 03:00`.
  static String nextChip(int hour) => 'next ${_hour(hour)}';

  /// The running hero's sub, such as `Packing tables · 19 of 31`.
  static String packingTables(int done, int total) =>
      'Packing tables$separator$done of $total';

  /// The running card's counter, such as `19 / 31`.
  static String packedCounter(int done, int total) => '$done / $total';

  /// How many days a copy was missed, such as `3 missed`.
  static String missedDays(int count) => '$count missed';

  /// How many copies the history keeps, such as `Keeps 7`.
  static String keeps(int count) => 'Keeps $count';

  /// `14 MB`, the size the hero sub draws.
  static String sizeShort(int? bytes) {
    if (bytes == null || bytes <= 0) return dash;
    return '${(bytes / 1000000).round()} MB';
  }

  /// `14.2 MB`, the size the copy rows draw.
  static String sizeExact(int? bytes) {
    if (bytes == null || bytes <= 0) return dash;
    return '${(bytes / 1000000).toStringAsFixed(1)} MB';
  }

  /// `31 tables`, or `1 table`.
  static String tables(int count) => count == 1 ? '1 table' : '$count tables';

  /// `14.2 MB · 31 tables`, the row's second line.
  static String copyLine(ExportRun run) =>
      '${sizeExact(run.sizeBytes)}$separator${tables(run.tableCount ?? 0)}';

  /// `14.2 MB · 31 tables` for a copy with no run behind it.
  static String targetLine(RestoreTarget target) =>
      '${sizeExact(target.sizeBytes)}$separator${tables(target.tableCount ?? 0)}';

  /// `05 Dec · 03:02`, in IST.
  static String copyTitle(ExportRun run) =>
      '${dayShort(run.dayKey)}$separator${_clock(run.at)}';

  /// `Last copy 12h ago · 14 MB`, or without the size.
  static String lastCopy(DateTime? at, DateTime now, {int? sizeBytes}) {
    final when = at == null ? 'never' : 'Last copy ${ago(at, now)}';
    return sizeBytes == null ? when : '$when$separator${sizeShort(sizeBytes)}';
  }

  /// `Saved to Documents/Heliolytics`.
  static String savedTo(String? folder) =>
      'Saved to ${folder == null || folder.isEmpty ? dash : folder}';

  /// `Restore 04 Dec?`, the confirm title.
  static String restoreTitleFor(String? dayKey) =>
      'Restore ${dayKey == null ? 'this copy' : dayShort(dayKey)}?';

  /// `From 04 Dec`, the restored hero's sub.
  static String fromDay(String? dayKey) =>
      'From ${dayKey == null ? 'a copy' : dayShort(dayKey)}';

  /// The reason a copy or request failed, as one line.
  static String failureReason(BackupFailure? failure) => switch (failure) {
    BackupFailure.folderMissing => 'Folder is gone',
    BackupFailure.noSpace => 'Not enough space',
    BackupFailure.writeFailed => "Couldn't write the copy",
    BackupFailure.network => "Couldn't reach the folder",
    BackupFailure.server => 'Try again later',
    BackupFailure.unavailable => actionUnavailable,
    null => 'Try again later',
  };

  /// The reason a failed action shows, as one line, with the schedule's
  /// rollback failure after it when both failed.
  static String actionReason(
    BackupFailedAction? action,
    Object? error, {
    Object? rollbackError,
  }) {
    final base = switch (action) {
      BackupFailedAction.folder => actionFolder,
      BackupFailedAction.daily => actionDaily,
      BackupFailedAction.saveCopy => actionSaveCopy,
      null => bannerAction,
    };
    if (error is CapabilityUnavailable) {
      return '$base$separator$actionUnavailable';
    }
    return rollbackError == null ? base : '$base$separator$actionRollback';
  }

  /// `12h ago`, `1 day ago`, `3 days ago`; `just now` in the first hour.
  static String ago(DateTime at, DateTime now) => timeAgo(at, now);

  /// `04 Dec`, the day part of an Asia/Kolkata day key.
  static String dayShort(String dayKey) {
    final parts = dayKey.split('-');
    final month = int.tryParse(parts.length > 1 ? parts[1] : '');
    final day = int.tryParse(parts.length > 2 ? parts[2] : '');
    if (month == null || day == null || month < 1 || month > 12) {
      return dayKey;
    }
    return '${_two(day)} ${_months[month - 1]}';
  }

  /// `4,120`, how the restore signals group their counts.
  static String count(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _hour(int hour) =>
      formatWallClock(DateTime.utc(2026, 1, 1, hour));

  static String _clock(DateTime at) => formatWallClock(istWallClock(at));

  static String _two(int value) => value.toString().padLeft(2, '0');
}
