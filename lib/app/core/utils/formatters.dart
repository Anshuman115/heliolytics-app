import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';

final _stepsFmt = NumberFormat.decimalPattern();
final _shortDayFmt = DateFormat.MMMEd();
final _timeFmt = DateFormat.MMMEd().add_jm();

String initials(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  return name.trim().split(RegExp(r'\s+')).take(2)
      .map((part) => part[0]).join().toUpperCase();
}

String formatStepCount(int steps) => _stepsFmt.format(steps);

int _daysBeforeIstToday(DateTime date, DateTime? now) =>
    istToday(now: now).difference(date).inDays;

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
  return _shortDayFmt.format(d);
}

String formatNavDayLabel(String dayKey, {DateTime? now}) {
  final DateTime d;
  try {
    d = dayKeyToDate(dayKey);
  } on FormatException {
    return dayKey.toUpperCase();
  }
  final diff = _daysBeforeIstToday(d, now);
  if (diff == 0) return 'TODAY';
  if (diff == 1) return 'YESTERDAY';
  return _shortDayFmt.format(d).toUpperCase();
}

String formatSleepComparisonDay(String dayKey) {
  final DateTime date;
  try {
    date = dayKeyToDate(dayKey);
  } on FormatException {
    return dayKey;
  }
  return _shortDayFmt.format(date);
}

String formatWorkoutTime(DateTime dt) => _timeFmt.format(istWallClock(dt));

final _jmFmt = DateFormat.jm();

/// A clock time on the IST wall clock in the chosen 12 h or 24 h format.
String formatChartTime(DateTime dt) => formatWallClock(istWallClock(dt));

/// Clock time on the IST wall clock, for activity and stress labels.
String formatTimeOfDay(DateTime dt) => _jmFmt.format(istWallClock(dt));

String formatDurationSec(int sec) {
  if (sec >= 3600) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    return '${h}h ${m}m';
  }
  return '${sec ~/ 60}m ${sec % 60}s';
}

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

String formatSleepDurationShort(int? mins) {
  if (mins == null) return '—';
  final h = mins ~/ 60;
  final m = mins % 60;
  return '$h:${m.toString().padLeft(2, '0')}';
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
