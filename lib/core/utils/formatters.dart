import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/display_format.dart';

final _stepsFmt = NumberFormat.decimalPattern();
final _weekdayFmt = DateFormat('EEE d MMM');
final _shortDateFmt = DateFormat('d MMM');

String initials(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  return name.trim().split(RegExp(r'\s+')).take(2)
      .map((part) => part[0]).join().toUpperCase();
}

String formatStepCount(int steps) => _stepsFmt.format(steps);

/// The rounded share of a positive [goal] reached, e.g. `75`. It reads 100
/// only once the goal is met, and keeps counting above it.
int displayGoalPercent(num actual, num goal) {
  final percent = (actual * 100 / goal).round();
  return actual < goal && percent > 99 ? 99 : percent;
}

int _daysBeforeIstToday(DateTime date, DateTime? now) =>
    istToday(now: now).difference(date).inDays;

/// `+0.3`, `−0.2` with the true minus sign, or a bare `0.0` when it rounds to
/// zero.
String formatSigned(double value, int decimals) {
  final digits = value.abs().toStringAsFixed(decimals);
  if (double.parse(digits) == 0) return digits;
  return value < 0 ? '\u2212$digits' : '+$digits';
}

/// `24 Nov`, the short date an axis or a range draws.
String formatShortDate(String dayKey) =>
    _shortDateFmt.format(dayKeyToDate(dayKey));

/// The span a page head names for the Day, W, M, 6M or Y tile at [period].
String periodStatus(
  int period, {
  required String dayKey,
  required bool isToday,
}) => switch (period) {
  0 => isToday ? 'Today' : formatShortDate(dayKey),
  1 => '7 days',
  2 => '30 days',
  3 => '6 months',
  _ => '12 months',
};

String formatDayLabel(String dayKey, {DateTime? now}) {
  final DateTime d;
  try {
    d = dayKeyToDate(dayKey);
  } on FormatException {
    return dayKey;
  }
  final diff = _daysBeforeIstToday(d, now);
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return _weekdayFmt.format(d);
}

/// A clock time on the IST wall clock in the chosen 12 h or 24 h format.
String formatChartTime(DateTime dt) => formatWallClock(istWallClock(dt));

/// `8h` on the hour, `7h 30m` otherwise: the compact duration a caption or a
/// big number draws.
String formatHoursMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
}

String formatSleepMins(int? mins) {
  if (mins == null) return '—';
  return '${mins ~/ 60}h ${mins % 60}m';
}

String formatLoad(double? load) {
  if (load == null) return '—';
  return load.toStringAsFixed(1);
}

/// A workout duration as the OpenPencil clock form: `42:18`, or `1:05:20` past an
/// hour.
String formatClockDuration(int sec) {
  final hours = sec ~/ 3600;
  final minutes = (sec % 3600) ~/ 60;
  final seconds = (sec % 60).toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
      : '$minutes:$seconds';
}
