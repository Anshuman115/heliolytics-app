import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/display_format.dart';

/// The words the Sleep times and Deleted sleep screens put around their
/// numbers.
abstract final class SleepEditCopy {
  static final DateFormat _day = DateFormat('EEE d MMM');

  // Sleep times.
  static const String sleepTimes = 'Sleep times';
  static const String napTimes = 'Nap times';
  static const String inBed = ' in bed';
  static const String arrow = ' \u2192 ';
  static const String strapTimes = "strap's times";
  static const String edited = 'edited';
  static const String notSaved = 'not saved';
  static const String checkTimes = 'check times';
  static const String napPill = 'nap';
  static const String dragEnds = 'DRAG THE ENDS';
  static const String heartRateCaption = 'Heart rate falls when you sleep.';
  static const String bed = 'BED';
  static const String up = 'UP';
  static const String start = 'START';
  static const String end = 'END';
  static const String useStrapTimes = "Use the strap's times";
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving';
  static String earlier(String end) => '$end earlier';
  static String later(String end) => '$end later';
  static const String retry = 'Retry';
  static const String wakeBeforeBed = 'Wake is before bed';
  static const String upBeforeBed = 'Up is before bed';
  static const String moveHandle = 'Move a handle to fix it.';
  static const String couldNotSave = "Couldn't save times";
  static const String noCloudEditsKept = 'No cloud. Edits kept.';
  static const String couldNotLoad = 'Could not load';
  static const String timesDidNotArrive = "Sleep times didn't arrive.";
  static const String dash = '\u2014';

  // Delete sleep.
  static const String deleteSleep = 'DELETE SLEEP';
  static const String deleteTitle = "Delete last night's sleep?";
  static const String leavesTotals = 'Leaves totals and scores';
  static const String heartRateStays = 'Heart rate stays';
  static String restoreForDays(int days) => 'Restore for $days days';
  static const String delete = 'Delete';
  static const String deleting = 'Deleting';
  static const String nightDidNotArrive = "The night didn't arrive.";
  static const String couldNotDelete = "Couldn't delete";
  static const String noCloudNothingChanged = 'No cloud. Nothing changed.';
  static const String tryAgain = 'Try again';
  static const String lastNightDeleted = "Last night's sleep deleted";
  static const String undo = 'Undo';

  // Deleted sleep.
  static const String deletedSleep = 'Deleted sleep';
  static const String backWithinDays = 'Back within 7 days';
  static const String toRestore = 'to restore';
  static const String keptThenGone = 'Kept 7 days, then gone';
  static const String none = 'none';
  static const String nothingDeleted = 'Nothing deleted';
  static const String waitsHere = 'Deleted sleep waits here 7 days.';
  static const String restore = 'Restore';
  static const String restoring = 'Restoring';
  static const String restored = 'Sleep restored';
  static const String couldNotRestore = "Couldn't restore";
  static const String nothingChanged = 'Nothing changed.';
  static const String restoreSleep = 'RESTORE SLEEP';
  static const String restoreTitle = 'Restore this sleep?';
  static const String countsInTotals = 'Counts in totals again';
  static String scoreBack(int score) => 'Score back to $score';
  static const String keptForDays = 'kept for 7 days';
  static const String nothingToRestore = 'nothing to restore';
  static const String napSuffix = ' \u00b7 nap';
  static const String separator = ' \u00b7 ';
  static const String enDash = '\u2013';

  /// `Mon 30 Nov`.
  static String dayLabel(String dayKey) => _day.format(DateTime.parse(dayKey));

  /// `MON 30 NOV`, the caption above the trim bar.
  static String dayCaption(String dayKey) => dayLabel(dayKey).toUpperCase();

  /// `22:58` from a clock minute of the day.
  static String clock(int minutes) {
    final rest = minutes % (24 * 60);
    return formatWallClock(DateTime.utc(2026, 1, 1, rest ~/ 60, rest % 60));
  }

  /// `22:58 → 06:44`.
  static String range(int startClock, int endClock) =>
      '${clock(startClock)}$arrow${clock(endClock)}';

  /// One end as a screen reader says it: `BED 22:58`.
  static String clockSpoken(String end, int minutes) =>
      '$end ${clock(minutes)}';

  /// `22:58 → 06:44 in bed`: the span the heading's duration measures.
  static String inBedLine(int startClock, int endClock) =>
      '${range(startClock, endClock)}$inBed';

  /// `22:58` for a session instant, in IST.
  static String clockOf(DateTime? instant) =>
      instant == null ? dash : formatWallClock(istWallClock(instant));

  /// `22:58\u{2013}06:44`, the sheet's times line.
  static String sessionTimes(DateTime? start, DateTime? end) =>
      '${clockOf(start)}$enDash${clockOf(end)}';

  /// `Mon 30 Nov \u00b7 22:58\u201306:44`, and the length when the sheet
  /// states it.
  static String sheetLine(
    String day,
    DateTime? start,
    DateTime? end, [
    String? length,
  ]) {
    final times = '$day$separator${sessionTimes(start, end)}';
    return length == null ? times : '$times$separator$length';
  }

  /// `Mon 30 Nov`, with ` \u00b7 nap` on a nap's row.
  static String rowDay(String? dayKey, bool nap) {
    final day = dayKey == null ? dash : dayLabel(dayKey);
    return nap ? '$day$napSuffix' : day;
  }

  /// `22:58 \u2192 06:44 \u00b7 7h 46m`, the list row's times line.
  static String rowTimes(DateTime? start, DateTime? end, String length) =>
      '${clockOf(start)}$arrow${clockOf(end)}$separator$length';

  /// `7h 46m`, and `42m` under an hour.
  static String duration(int? minutes) {
    if (minutes == null) return '${dash}h ${dash}m';
    if (minutes < 60) return '${minutes}m';
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return '${minutes ~/ 60}h ${rest}m';
  }

  /// `Times saved · score 85`, or `Times saved` when the server sent none.
  static String savedToast(int? score) =>
      score == null ? 'Times saved' : 'Times saved$separator score $score';

  /// `6 d left`, and `1 d left`.
  static String daysLeft(int days) => '$days d left';

  /// `Sleep restored · Mon 30 Nov`.
  static String restoredToast(String dayLabel) =>
      'Sleep restored$separator$dayLabel';
}
