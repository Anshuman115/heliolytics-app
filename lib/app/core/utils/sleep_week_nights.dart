import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';

/// One entry per day of the [window] days ending on [dayKey], oldest first.
/// A day the plan has a finished night for carries that night; every other
/// day, today included, is null.
List<SleepPlanNight?> sleepNightsEnding(
  Iterable<SleepPlanNight>? nights,
  String dayKey, {
  int window = 7,
}) {
  final byKey = {
    for (final night in nights ?? const <SleepPlanNight>[]) night.dayKey: night,
  };
  return [
    for (var index = window - 1; index >= 0; index--)
      byKey[shiftDayKey(dayKey, -index)],
  ];
}
