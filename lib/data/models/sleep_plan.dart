import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/json_converters.dart';

part 'sleep_plan.g.dart';

/// Where the plan's target came from: the Goals sleep target or the
/// profile's need.
enum SleepTargetSource {
  @JsonValue('goal')
  goal,
  @JsonValue('need')
  need,
}

/// How many nights of the plan have been worn, out of how many settle it.
@JsonSerializable()
class SleepPlanNights {
  const SleepPlanNights({required this.n, required this.of});

  final int n;
  final int of;

  /// True while the plan still learns from the nights so far.
  bool get isLearning => of > 0 && n < of;

  factory SleepPlanNights.fromJson(Map<String, dynamic> json) =>
      _$SleepPlanNightsFromJson(json);

  Map<String, dynamic> toJson() => _$SleepPlanNightsToJson(this);
}

/// One finished night of the plan, for the plan's week dots.
@JsonSerializable()
class SleepPlanNight {
  const SleepPlanNight({required this.dayKey, required this.result});

  final String dayKey;

  /// `hit`, `near` or `miss` against the plan for that night.
  final String result;

  factory SleepPlanNight.fromJson(Map<String, dynamic> json) =>
      _$SleepPlanNightFromJson(json);

  Map<String, dynamic> toJson() => _$SleepPlanNightToJson(this);
}

/// `GET /api/sleep-plan`: the plan the server computes from the profile's
/// sleep need and the chosen wake times. Every field is null while the plan
/// is not set; times are local `HH:MM` strings.
@JsonSerializable()
class SleepPlan {
  const SleepPlan({
    this.sleepNeedMin,
    this.targetMin,
    this.targetSource,
    this.wakeWeekday,
    this.wakeWeekend,
    this.daysMask,
    this.windDownLeadMin,
    this.bedtime,
    this.nightsWorn,
    this.nights,
    this.updatedAt,
  });

  /// The sleep need read from the profile. The plan keeps no second copy.
  @JsonKey(includeIfNull: false)
  final int? sleepNeedMin;

  /// The minutes the plan counts back from the wake time: the Goals sleep
  /// target once one is set, else the need.
  @JsonKey(includeIfNull: false)
  final int? targetMin;

  /// Whether [targetMin] is the goal or the need. Null while unknown.
  @JsonKey(
    includeIfNull: false,
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final SleepTargetSource? targetSource;
  @JsonKey(includeIfNull: false)
  final String? wakeWeekday;
  @JsonKey(includeIfNull: false)
  final String? wakeWeekend;

  /// Seven flags, Monday first, for the nights the plan runs.
  @JsonKey(includeIfNull: false)
  final String? daysMask;

  /// How long before lights out the wind down starts.
  @JsonKey(includeIfNull: false)
  final int? windDownLeadMin;

  /// The lights-out time the server computes from the wake times, the sleep
  /// need and the days mask.
  @JsonKey(includeIfNull: false)
  final String? bedtime;
  @JsonKey(includeIfNull: false)
  final SleepPlanNights? nightsWorn;

  /// The finished nights the plan's week dots draw, newest last.
  @JsonKey(includeIfNull: false)
  final List<SleepPlanNight>? nights;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? updatedAt;

  /// True once a wake time is saved. The server leaves [bedtime] null while
  /// the sleep need is unknown, so a saved plan can still lack lights out.
  bool get isSet => wakeWeekday != null || wakeWeekend != null;

  /// The wake time of the sleep that starts on [todayKey]'s night. It ends
  /// the next day, so that day's type picks the time: Friday night wakes by
  /// the weekend time, Sunday night by the weekday time. The server's
  /// [bedtime] counts toward the same day.
  String? nextWake(String todayKey) {
    final weekday = dayKeyToDate(shiftDayKey(todayKey, 1)).weekday;
    final weekend = weekday == DateTime.saturday || weekday == DateTime.sunday;
    return weekend ? wakeWeekend : wakeWeekday;
  }

  /// True when the mask leaves the day [todayKey]'s night ends on off, so the
  /// plan has no lights out time for it.
  bool nextNightOff(String todayKey) {
    final mask = daysMask;
    if (mask == null || mask.length != 7) return false;
    return mask[dayKeyToDate(shiftDayKey(todayKey, 1)).weekday - 1] == '0';
  }

  /// [bedtime] in minutes after local midnight; null when absent or unparsable.
  int? get bedtimeMin => _minutesAfterMidnight(bedtime);

  int? get wakeWeekdayMin => _minutesAfterMidnight(wakeWeekday);

  int? get wakeWeekendMin => _minutesAfterMidnight(wakeWeekend);

  /// The clock time the wind down starts: [bedtime] minus the plan's lead.
  String? get windDownTime {
    final wind = windDownMin;
    return wind == null ? null : _clock(wind);
  }

  /// [windDownTime] in minutes after local midnight.
  int? get windDownMin {
    final bed = bedtimeMin;
    if (bed == null) return null;
    return (bed - effectiveWindDownLeadMin) % (24 * 60);
  }

  /// The lead before lights out when the plan has not saved one.
  static const int defaultWindDownLeadMin = 45;

  /// [windDownLeadMin], or [defaultWindDownLeadMin] while none is saved. Every
  /// reader of the lead goes through this.
  int get effectiveWindDownLeadMin => windDownLeadMin ?? defaultWindDownLeadMin;

  static int? _minutesAfterMidnight(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  static String _clock(int minutes) {
    final ofDay = minutes % (24 * 60);
    final hour = (ofDay ~/ 60).toString().padLeft(2, '0');
    final minute = (ofDay % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  factory SleepPlan.fromJson(Map<String, dynamic> json) =>
      _$SleepPlanFromJson(json);

  Map<String, dynamic> toJson() => _$SleepPlanToJson(this);
}

/// `PUT /api/sleep-plan`: the plan fields the wake time sheet spends. The
/// server keeps the sleep need on the profile, recomputes the bedtime and
/// answers with the stored plan.
@JsonSerializable()
class SleepPlanUpdate {
  const SleepPlanUpdate({
    required this.wakeWeekday,
    required this.wakeWeekend,
    required this.daysMask,
    this.windDownLeadMin,
  });

  /// Local `HH:MM`.
  final String wakeWeekday;

  /// Local `HH:MM`.
  final String wakeWeekend;

  /// Seven flags, Monday first, for the nights the plan runs.
  final String daysMask;

  /// Sent only when the wind down lead changes.
  @JsonKey(includeIfNull: false)
  final int? windDownLeadMin;

  factory SleepPlanUpdate.fromJson(Map<String, dynamic> json) =>
      _$SleepPlanUpdateFromJson(json);

  Map<String, dynamic> toJson() => _$SleepPlanUpdateToJson(this);
}
