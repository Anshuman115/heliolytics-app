import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';

/// When a waiting reminder stays silent: the sleep plan's lights out to wake
/// time on the nights the plan runs, else 22:00 to 08:00. IST, like every
/// clock time in the app.
class NightWindow {
  const NightWindow({
    this.bedtimeMin,
    this.wakeWeekdayMin,
    this.wakeWeekendMin,
    this.daysMask,
  });

  factory NightWindow.fromPlan(SleepPlan plan) => NightWindow(
    bedtimeMin: plan.bedtimeMin,
    wakeWeekdayMin: plan.wakeWeekdayMin,
    wakeWeekendMin: plan.wakeWeekendMin,
    daysMask: plan.daysMask,
  );

  static const Duration _defaultStartBeforeMidnight = Duration(hours: 2);
  static const Duration _defaultEnd = Duration(hours: 8);

  final int? bedtimeMin;
  final int? wakeWeekdayMin;
  final int? wakeWeekendMin;

  /// Seven flags, Monday first, indexed by the day the night ends on.
  final String? daysMask;

  String encode() =>
      '${bedtimeMin ?? ''},${wakeWeekdayMin ?? ''},'
      '${wakeWeekendMin ?? ''},${daysMask ?? ''}';

  static NightWindow decode(String? text) {
    final parts = text?.split(',');
    if (parts == null || parts.length != 4) return const NightWindow();
    return NightWindow(
      bedtimeMin: int.tryParse(parts[0]),
      wakeWeekdayMin: int.tryParse(parts[1]),
      wakeWeekendMin: int.tryParse(parts[2]),
      daysMask: parts[3].isEmpty ? null : parts[3],
    );
  }

  /// [at] itself when it is outside the night, else the end of that night.
  DateTime deliverAt(DateTime at) {
    final wall = istWallClock(at);
    final today = DateTime.utc(wall.year, wall.month, wall.day);
    for (final day in [today, today.add(const Duration(days: 1))]) {
      final (start, end) = _nightEnding(day);
      if (!wall.isBefore(start) && wall.isBefore(end)) {
        return end.subtract(const Duration(seconds: istOffsetSec));
      }
    }
    return at.toUtc();
  }

  /// The wake time on [day], or null when the plan is not on for it.
  int? wakeMinFor(DateTime day) {
    final mask = daysMask;
    if (mask == null || mask.length != 7 || mask[day.weekday - 1] != '1') {
      return null;
    }
    return day.weekday >= DateTime.saturday ? wakeWeekendMin : wakeWeekdayMin;
  }

  (DateTime, DateTime) _nightEnding(DateTime day) {
    final bed = bedtimeMin;
    final wake = wakeMinFor(day);
    if (bed != null && wake != null) {
      final start = day.add(
        Duration(minutes: bed >= 12 * 60 ? bed - 24 * 60 : bed),
      );
      final end = day.add(Duration(minutes: wake));
      if (start.isBefore(end)) return (start, end);
    }
    return (day.subtract(_defaultStartBeforeMidnight), day.add(_defaultEnd));
  }
}
