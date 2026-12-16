import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// Every word and number format on Health metrics › Time to recover. OpenPencil's
/// frames for `health-metrics/time-to-recover` carry the text; the controller
/// carries the numbers and the rules.
abstract final class TimeToRecoverCopy {
  static const String title = 'Time to recover';
  static const String caption = 'TIME TO RECOVER';

  /// The dot the window line and a workout's window join their parts with.
  static const String dot = ' \u00b7 ';

  /// `22 H WINDOW`, or the caption a day with no workout draws.
  static const String windowPlaceholder = 'RECOVERY WINDOW';

  static const String hoursLeftUnit = 'h left';
  static const String readyBy = 'READY BY';

  /// The hero's word in place of the number once the window closed.
  static const String readyWord = 'Ready';

  static const String recentWorkouts = 'Recent workouts';
  static const String onItsOwn = 'On its own';
  static const String longestSetsTime = 'Longest one sets your time.';

  static const String goodToGo = 'good to go';
  static const String noRecentWorkout = 'No recent workout';
  static const String restCountsToo = 'rest counts too';
  static const String startWorkout = 'Start workout';
  static const String showsAfterNext = 'Shows after your next workout.';
  static const String nothingToShow = 'Nothing to show.';
  static const String couldNotLoad = "Couldn't load";
  static const String checkConnection = 'check your connection';
  static const String savedCopy = 'saved copy';
  static const String savedCopyLabel = 'Saved copy';
  static const String done = 'Done';

  static final DateFormat _clockFormat = DateFormat('HH:mm');
  static final DateFormat _weekdayFormat = DateFormat('EEE');
  static final DateFormat _dayHeaderFormat = DateFormat('EEE d MMM');

  /// `05:52`, the IST wall clock of an instant.
  static String clock(DateTime instant) =>
      _clockFormat.format(istWallClock(instant));

  /// `Tue`, the IST weekday of an instant.
  static String weekday(DateTime instant) =>
      _weekdayFormat.format(istWallClock(instant));

  /// `Mon 30 Nov`, the day the page shows.
  static String dayHeader(String dayKey) =>
      _dayHeaderFormat.format(dayKeyToDate(dayKey));

  /// `Tue 1 Dec`, the IST day an instant falls on. The recovered frame names
  /// the day the window closes.
  static String dayHeaderOf(DateTime instant) =>
      _dayHeaderFormat.format(istWallClock(instant));

  /// `22 H WINDOW`, or the placeholder caption when the server sends no
  /// window.
  static String windowCaption(int? hours) =>
      hours == null ? windowPlaceholder : '$hours H WINDOW';

  /// `13 h done`, `22 h done`.
  static String hoursDone(int hours) => '$hours h done';

  /// `9 h left`, the hero's unit over the number.
  static String hoursLeft(int hours) => '$hours $hoursLeftUnit';

  /// `Ready Tue 05:52`, the chip beside the hours left.
  static String readyChip(DateTime readyAt) =>
      '$readyWord ${weekday(readyAt)} ${clock(readyAt)}';

  /// `Recovered 05:52`, the chip of a finished window.
  static String recoveredChip(DateTime readyAt) =>
      'Recovered ${clock(readyAt)}';

  /// `Saved copy · 21:02`, the notice over a saved copy.
  static String savedCopyAt(String clock) => '$savedCopyLabel$dot$clock';

  /// `Since Tue 05:52`, the line under a finished window's dots.
  static String since(DateTime readyAt) =>
      'Since ${weekday(readyAt)} ${clock(readyAt)}';

  /// `After Outdoor Running · ended 07:52`, the line under the hour dots.
  static String afterWorkout(String title, DateTime endedAt) =>
      'After $title${dot}ended ${clock(endedAt)}';

  /// `Ended 07:52 · 22 h`, a workout row's second line.
  static String ended(DateTime endedAt, int windowHours) =>
      'Ended ${clock(endedAt)}$dot$windowHours h';

  /// The row's right-hand status: the rounded hours left, or Done.
  static String status(int? hours) => hours == null ? done : hoursLeft(hours);

  /// OpenPencil draws footprints for runs and walks and a standing figure for yoga,
  /// the same rule the Activity page draws.
  static IconData iconFor(String title) {
    final name = title.toLowerCase();
    const body = ['yoga', 'pilates', 'stretch', 'mind', 'breath'];
    if (body.any(name.contains)) return TdIcons.personStanding;
    return TdIcons.footprints;
  }
}
