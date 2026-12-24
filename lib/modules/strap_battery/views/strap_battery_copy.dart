// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/battery_history.dart';
import 'package:heliolytics/modules/strap_battery/controllers/strap_battery_controller.dart';

/// The words the Battery page puts around its numbers.
abstract final class StrapBatteryCopy {
  static const String retrying = 'Retrying…';
  static const String connecting = 'Connecting…';
  static const String reading = 'Reading…';
  static const String snoozeFailed = "Couldn't snooze. Try again.";
  static const String title = 'Battery';
  static const String batteryCaps = 'BATTERY';
  static const String percent = '%';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';

  static const String last14Days = 'LAST 14 DAYS';
  static const String levelAtDayEnd = 'Level at day end';
  static const String loading = 'Loading';
  static const String unavailable = 'Unavailable';
  static const String noLevelsYet = 'No levels yet';
  static const String full = 'Full';
  static const String half = 'Half';
  static const String low = 'Low';
  static const String charged = 'Charged';
  static const String chargedSignal = 'Charged';
  static const String drainSignal = 'Drain';
  static const String chargesSignal = 'Charges';
  static const String leftSignal = 'Left';
  static const String remindAt15 = 'Remind at 15%';
  static const String charging = 'CHARGING';
  static const String wearDataPaused = 'Wear data paused';
  static const String retry = 'Retry';
  static const String scan = 'Scan';
  static const String read = 'Read';
  static const String snooze = 'Snooze';
  static const String dismiss = 'Dismiss';

  static const String offlineTitle = "You're offline";
  static const String showingSavedCopy = 'Showing saved copy';
  static const String historyFailedTitle = "Couldn't load history";
  static const String cloudDidNotAnswer = "Cloud didn't answer";
  static const String strapNotConnected = 'Strap not connected';
  static const String batteryUnknownTitle = 'Battery unknown';
  static const String strapNotReadYet = 'Strap not read yet';
  static const String criticalTitle = 'Critical battery';
  static const String stopsAt3 = 'Stops tracking at 3%';
  static const String drainingFastTitle = 'Draining fast';
  static const String batteryLowTitle = 'Battery low';

  static const String onCharger = 'On charger';
  static const String fromStrap = 'From strap';
  static const String notLive = 'Not live';
  static const String neverRead = 'Never read';
  static const String drainPerDay = 'DRAIN PER DAY';
  static const String usual = 'Usual';
  static const String now = 'Now';
  static const String allDaySpo2 = 'All-day SpO2';

  static const String noEstimate = 'No estimate';
  static const String noReading = 'No reading';

  /// The hand-written footer line for each note.
  static String footer(BatteryFooterNote note) => switch (note) {
    BatteryFooterNote.readingStrap => 'reading strap',
    BatteryFooterNote.chargeNow => 'charge now',
    BatteryFooterNote.chargeTonight => 'charge tonight',
    BatteryFooterNote.lastsAllWeek => 'lasts all week',
    BatteryFooterNote.thirstyStrap => 'thirsty strap',
    BatteryFooterNote.toppingUp => 'topping up',
    BatteryFooterNote.tryAgain => 'try again',
    BatteryFooterNote.offline => 'offline',
    BatteryFooterNote.outOfRange => 'out of range',
    BatteryFooterNote.notReadYet => 'not read yet',
    BatteryFooterNote.none => '',
  };

  /// `~9 days left`, `~1 day left` or `~12h left`; null when there is no
  /// estimate.
  static String? daysLeftChip(int? level, int? drainPerDay) {
    if (level == null || drainPerDay == null || drainPerDay <= 0) return null;
    final days = level ~/ drainPerDay;
    if (days >= 1) return days == 1 ? '~1 day left' : '~$days days left';
    final hours = level * 24 ~/ drainPerDay;
    return '~${hours}h left';
  }

  /// `~12h` or `~3 days` for the Left signal tile.
  static String? leftSignalValue(int? level, int? drainPerDay) {
    if (level == null || drainPerDay == null || drainPerDay <= 0) return null;
    final days = level ~/ drainPerDay;
    if (days >= 1) return days == 1 ? '~1 day' : '~$days days';
    final hours = level * 24 ~/ drainPerDay;
    return '~${hours}h';
  }

  static String percentPerDay(int? drain) =>
      drain == null ? dash : '$drain%/day';

  static String charges(int? count) => count == null ? dash : '$count\u00d7';

  /// `Sat 28` in IST for the last full charge.
  static String chargedDate(DateTime? at) {
    if (at == null) return dash;
    final wall = at.add(const Duration(hours: 5, minutes: 30));
    return DateFormat('EEE d').format(wall);
  }

  /// `20:40` in IST for the charging start.
  static String timeOfDay(DateTime at) {
    final wall = at.add(const Duration(hours: 5, minutes: 30));
    return formatWallClock(wall);
  }

  /// `Since 20:40`.
  static String since(DateTime at) => 'Since ${timeOfDay(at)}';

  /// `Synced 12m ago` or `Saved 12m ago`.
  static String syncedAgo(Duration? ago, {required bool saved}) {
    final prefix = saved ? 'Saved' : 'Synced';
    if (ago == null) return '$prefix just now';
    if (ago.inMinutes < 1) return '$prefix just now';
    if (ago.inMinutes < 60) return '$prefix ${ago.inMinutes}m ago';
    if (ago.inHours < 24) return '$prefix ${ago.inHours}h ago';
    return '$prefix ${ago.inDays}d ago';
  }

  /// `Read 2h ago`.
  static String readAgo(Duration? ago) {
    if (ago == null) return 'Read just now';
    if (ago.inMinutes < 1) return 'Read just now';
    if (ago.inMinutes < 60) return 'Read ${ago.inMinutes}m ago';
    if (ago.inHours < 24) return 'Read ${ago.inHours}h ago';
    return 'Read ${ago.inDays}d ago';
  }

  /// `Out of range \u00b7 last 84%`.
  static String outOfRangeLine(int? level) =>
      level == null ? 'Out of range' : 'Out of range \u00b7 last $level%';

  /// `22% a day \u00b7 usually 9%`.
  static String drainLine(int? now, int? usual) =>
      '${now ?? dash}% a day \u00b7 usually ${usual ?? dash}%';

  /// `2.4x usual`.
  static String ratioLabel(double? ratio) =>
      ratio == null ? '' : '${ratio.toStringAsFixed(1)}x usual';

  /// `Full in ~1h 10m`; null when the strap did not report a charge time.
  static String? fullIn(int? minutes) {
    if (minutes == null || minutes < 0) return null;
    if (minutes < 60) return 'Full in ~${minutes}m';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? 'Full in ~${hours}h' : 'Full in ~${hours}h ${rest}m';
  }

  /// The weekday letters, Monday first.
  static const List<String> weekdayLetters = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];
}

/// One day's dot in the charge history grid.
enum BatteryDayKind { good, fair, low, empty, charged, today, todayCharging }

/// The classification of one day-end level: full at 50 or more, half at 15
/// or more, low below that. A charge that day draws the zap mark.
BatteryDayKind batteryDayKind(
  BatteryHistoryPoint point, {
  required bool isToday,
}) {
  final charged = (point.chargeState ?? 0) != 0;
  if (isToday) {
    return charged ? BatteryDayKind.todayCharging : BatteryDayKind.today;
  }
  if (charged) return BatteryDayKind.charged;
  if (point.level >= 50) return BatteryDayKind.good;
  if (point.level >= 15) return BatteryDayKind.fair;
  return BatteryDayKind.low;
}
