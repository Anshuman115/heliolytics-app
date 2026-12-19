import 'package:heliolytics/app/data/models/sleep_plan.dart';

/// When the wind down reminder fires: one clock time on some weekdays.
class WindDownSchedule {
  const WindDownSchedule({
    required this.hour,
    required this.minute,
    required this.weekdays,
    required this.lightsOut,
  });

  final int hour;
  final int minute;

  /// The weekdays it fires on, as [DateTime.monday] to [DateTime.sunday].
  final List<int> weekdays;

  /// The plan's lights out time, `HH:MM`.
  final String lightsOut;

  /// The strap alarm repeat mask: Monday is bit 0, Sunday bit 6.
  int get repeatMask => weekdays.fold(0, (mask, day) => mask | 1 << (day - 1));

  /// The reminder of [plan]: lights out minus the lead, on the evenings that
  /// start a night the plan runs. The plan's days mask is indexed by the day
  /// the night ends on, as [SleepPlan.nextNightOff] reads it. A lights out
  /// time before noon is after midnight, so the reminder can fall on the
  /// calendar day after the evening it belongs to. Null when the plan has no
  /// lights out time or no night.
  static WindDownSchedule? fromPlan(SleepPlan plan) {
    final bed = plan.bedtimeMin;
    final mask = plan.daysMask;
    final lightsOut = plan.bedtime;
    if (bed == null || lightsOut == null || mask == null || mask.length != 7) {
      return null;
    }
    final wind = bed - plan.effectiveWindDownLeadMin;
    final dayOffset = (bed < 12 * 60 ? 1 : 0) + (wind < 0 ? -1 : 0);
    final days = <int>{
      for (var evening = DateTime.monday; evening <= DateTime.sunday; evening++)
        if (mask[evening % 7] == '1') (evening - 1 + dayOffset) % 7 + 1,
    }.toList()..sort();
    if (days.isEmpty) return null;
    final minuteOfDay = wind % (24 * 60);
    return WindDownSchedule(
      hour: minuteOfDay ~/ 60,
      minute: minuteOfDay % 60,
      weekdays: days,
      lightsOut: lightsOut,
    );
  }
}
