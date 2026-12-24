// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';

/// The words the Alarms page puts around its numbers.
abstract final class StrapAlarmsCopy {
  static const String close = 'Close';
  static const String title = 'Alarms';
  static const String onTheStrap = 'ON THE STRAP';
  static const String readJustNow = 'Read just now';
  static const String notRead = 'Not read';
  static const String reading = 'Reading\u2026';
  static const String readingStrap = 'Reading strap\u2026';
  static const String addAlarm = 'Add alarm';
  static const String deleteAll = 'Delete all';
  static const String tapToStop = 'Tap the strap front to stop.';
  static const String connectToChange = 'Connect to change alarms.';

  static const String quietWakeUp = 'quiet wake-up';
  static const String sleepingIn = 'sleeping in';
  static const String nothingSet = 'nothing set';
  static const String noAnswer = 'no answer';
  static const String outOfRange = 'out of range';

  static const String offHero = 'Off';
  static const String silentCount = 'silent';
  static const String nothingWillBuzz = 'Nothing will buzz.';
  static const String noneHero = 'None';
  static const String noAlarmsChip = 'no alarms';
  static const String addOneSoftly = 'Add one to wake softly.';
  static const String noAlarmsOnStrap = 'No alarms on the strap.';

  static const String disconnectedTitle = 'Strap disconnected';
  static const String showingLastRead = 'Showing last read';
  static const String connect = 'Connect';
  static const String connecting = 'Connecting\u2026';
  static const String lastRead = 'last read';
  static const String newBadge = 'new';
  static const String once = 'Once';

  static const String couldNotRead = "Couldn't read strap";
  static const String didNotAnswer = "It didn't answer.";
  static const String notReadChip = 'not read';
  static const String tryAgain = 'Try again';
  static const String alarmsStay = 'Alarms stay on the strap.';

  static const String newCaption = 'NEW ALARM';
  static const String editCaption = 'EDIT ALARM';
  static const String repeatCaption = 'REPEAT';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String retry = 'Retry';
  static const String deleteAlarm = 'Delete alarm';
  static const String notSaved = 'Not saved';
  static const String strapDidNotAnswer = "Strap didn't answer.";
  static const String colon = ':';

  static const String deleteAllTitle = 'Delete all alarms?';
  static const String deleteAllSub = 'Removes every alarm from the strap.';

  static const String savedToast = 'Alarm saved';

  static const List<String> dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const List<String> weekdayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// `Read 2h ago`; OpenPencil draws the shared age as `Read 2m ago` and
  /// `Read 2d ago`, which the shared form does not produce.
  static String readAge(String? ago) => ago == null ? notRead : 'Read $ago';

  /// `Showing last read \u00b7 2 days ago`.
  static String showingLine(String? ago) =>
      ago == null ? showingLastRead : '$showingLastRead \u00b7 $ago';

  /// `3 silent`, the all-off hero chip.
  static String silent(int count) => '$count $silentCount';

  /// The repeat label for one alarm's seven flags, Monday first.
  static String daysLabel(String mask) {
    String flag(int index) =>
        mask.length == 7 && mask[index] == '1' ? weekdayShort[index] : '';
    final picked = [
      for (var index = 0; index < 7; index++)
        if (flag(index).isNotEmpty) flag(index),
    ];
    if (picked.isEmpty) return once;
    if (picked.length == 5 && mask == '1111100') return 'Weekdays';
    if (picked.length == 2 && mask == '0000011') return 'Weekends';
    if (picked.length == 7) return 'Every day';
    return picked.join(', ');
  }

  /// The repeat label for the edit sheet's picked days.
  static String pickedLabel(List<bool> days) =>
      daysLabel([for (final day in days) day ? '1' : '0'].join());

  /// `next \u00b7 Tue` for the next enabled alarm after [now], or just
  /// `next` when its repeat days are empty.
  static String nextChip(List<StrapAlarm> slots, DateTime now) {
    final next = nextAlarm(slots, now);
    if (next == null) return 'next';
    final (slot, days) = next;
    if (days.every((day) => !day)) return 'next';
    final at = istWallClock(now);
    for (var ahead = 0; ahead <= 7; ahead++) {
      final day = at.add(Duration(days: ahead));
      if (!days[day.weekday - 1]) continue;
      final parts = slot.time.split(':');
      final due = DateTime.utc(
        day.year,
        day.month,
        day.day,
        int.tryParse(parts.first) ?? 0,
        parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      );
      if (due.isAfter(at) || ahead > 0) {
        return 'next \u00b7 ${DateFormat('EEE', 'en_US').format(day)}';
      }
    }
    return 'next';
  }

  /// The next enabled alarm and its days ahead of the instant [now], in IST.
  static (StrapAlarm, List<bool>)? nextAlarm(
    List<StrapAlarm> slots,
    DateTime now,
  ) {
    final at = istWallClock(now);
    (StrapAlarm, List<bool>, Duration)? best;
    for (final slot in slots) {
      if (!slot.enabled) continue;
      final days = daysOf(slot.daysMask);
      // An alarm with no repeat day rings once, the next time its clock
      // time comes.
      final oneShot = !days.contains(true);
      final parts = slot.time.split(':');
      final hour = int.tryParse(parts.first) ?? 0;
      final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      for (var ahead = 0; ahead <= 7; ahead++) {
        final day = at.add(Duration(days: ahead));
        if (!oneShot && !days[day.weekday - 1]) continue;
        final due = DateTime.utc(day.year, day.month, day.day, hour, minute);
        if (ahead == 0 && !due.isAfter(at)) continue;
        final wait = due.difference(at);
        if (best == null || wait < best.$3) best = (slot, days, wait);
        break;
      }
    }
    return best == null ? null : (best.$1, best.$2);
  }

  /// The seven flags of [mask], Monday first.
  static List<bool> daysOf(String mask) => [
    for (var index = 0; index < 7; index++)
      mask.length == 7 && mask[index] == '1',
  ];
}
