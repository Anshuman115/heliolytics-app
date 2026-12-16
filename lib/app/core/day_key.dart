import 'package:heliolytics/app/core/ist_time.dart';

String dayKeyFor(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final _dayKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// A calendar date carried in UTC so day arithmetic ignores phone DST.
DateTime dayKeyToDate(String raw) {
  final match = _dayKeyPattern.firstMatch(raw);
  if (match == null) throw FormatException('Invalid date: $raw');
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    throw FormatException('Invalid date: $raw');
  }
  return date;
}

/// Today's IST day key, independent of the phone timezone.
String todayDayKey({DateTime? now}) => dayKeyFor(istToday(now: now));

/// True only for days that are closed on the IST calendar.
bool isFinalDayKey(String dayKey, {DateTime? now}) =>
    dayKey.compareTo(todayDayKey(now: now)) < 0;

/// [dayKey] moved by [days]; UTC arithmetic keeps the month and year exact.
String shiftDayKey(String dayKey, int days) {
  final date = dayKeyToDate(dayKey);
  return dayKeyFor(date.add(Duration(days: days)));
}

/// Days from the week's first day, [startWeekday], to [weekday]; both are
/// `DateTime.monday` to `DateTime.sunday`.
int daysSinceWeekStart(int weekday, int startWeekday) =>
    (weekday - startWeekday) % 7;

/// The day that starts [dayKey]'s week, when weeks start on [startWeekday].
String weekStartKey(String dayKey, {required int startWeekday}) {
  final date = dayKeyToDate(dayKey);
  final back = daysSinceWeekStart(date.weekday, startWeekday);
  return dayKeyFor(date.subtract(Duration(days: back)));
}
