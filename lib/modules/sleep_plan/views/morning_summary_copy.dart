import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';

/// The words the Morning summary page draws.
abstract final class MorningSummaryCopy {
  static const String title = 'Morning';
  static const String planCaption = 'PLAN';
  static const String nightCaption = 'NIGHT';

  static const String bed = 'Bed';
  static const String wake = 'Wake';
  static const String slept = 'Slept';

  static const String planHit = 'plan hit';
  static const String lastSeven = 'Last 7 nights';
  static const String openNight = 'Open night';
  static const String windDownEarlier = 'Wind down 30m earlier';
  static const String alarmStaysSet = 'Alarm stays set.';
  static const String retry = 'Retry';

  static const String missing = '\u2014';

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  /// `MON 30 NOV`, the night as OpenPencil writes it.
  static String dayLabel(String dayKey) {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey)).toUpperCase();
    } on FormatException {
      return dayKey.toUpperCase();
    }
  }

  /// Sleep minutes as OpenPencil writes them, e.g. `7h 46m` or `9m`.
  static String duration(int? minutes) {
    if (minutes == null) return missing;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return hours == 0
        ? '${rest}m'
        : '${hours}h ${rest.toString().padLeft(2, '0')}m';
  }

  static String need(int? minutes, {required bool fromGoal}) =>
      '${fromGoal ? 'Goal' : 'Need'} ${duration(minutes)}';

  static String short(int minutes) => '${duration(minutes)} short';

  static String upBeforeAlarm(String wake, String alarm) =>
      'Up $wake \u00b7 alarm $alarm';

  /// The same line when the night carries no strap alarm, so it names the
  /// planned wake, not an alarm that never existed.
  static String upBeforePlan(String wake, String plan) =>
      'Up $wake \u00b7 plan $plan';

  /// A signed delta as OpenPencil writes it, e.g. `+13m`, `+2h 03m`, `\u22121h 28m`.
  static String delta(int minutes) {
    final sign = minutes < 0 ? '\u2212' : '+';
    final hours = minutes.abs() ~/ 60;
    final rest = minutes.abs() % 60;
    return hours == 0
        ? '$sign${rest}m'
        : '$sign${hours}h ${rest.toString().padLeft(2, '0')}m';
  }

  static String buzzFired(String time) => 'Buzzed $time';

  static String buzzSet(String time) => 'Buzz set \u00b7 $time';

  static String stopLine(String time, int? taps) {
    if (taps == null) return 'Up $time.';
    if (taps == 1) return 'Up $time after a tap.';
    return 'Up $time after $taps taps.';
  }
}
