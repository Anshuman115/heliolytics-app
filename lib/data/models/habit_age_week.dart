import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/coverage.dart';

part 'habit_age_week.g.dart';

/// Why there is no estimate, in the order the server checks.
@JsonEnum(fieldRename: FieldRename.snake)
enum HabitAgeWithheldReason {
  needsBirthDate,
  ageOutOfRange,
  needsSex,
  notApplicable,
  preparing,
  building,
  notEnoughRestingHr,
  notEnoughSteps,
  notEnoughRegularity,
  notEnoughSleep,
  unknown,
}

/// The failed check that withholds the estimate, with its counts for the
/// coverage reasons.
@JsonSerializable()
class HabitAgeWithheld {
  const HabitAgeWithheld({required this.reason, this.have, this.need});

  @JsonKey(unknownEnumValue: HabitAgeWithheldReason.unknown)
  final HabitAgeWithheldReason reason;
  final int? have;
  final int? need;

  factory HabitAgeWithheld.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeWithheldFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeWithheldToJson(this);
}

/// One habit behind the estimate and what was observed.
@JsonSerializable()
class HabitAgeHabit {
  const HabitAgeHabit({
    required this.key,
    required this.label,
    required this.typical,
    this.effectYears,
    this.input,
    this.reason,
  });

  /// The habit's wire name, such as `sleep`.
  final String key;

  /// The row label the server chose, such as `Time asleep`.
  final String label;

  /// Years the habit adds to the estimate, negative when it takes years off;
  /// null when nothing was observed.
  final double? effectYears;

  /// The observation as display text, such as `7h 12m`.
  final String? input;

  /// The typical value as display text.
  final String typical;

  /// Why nothing was observed, such as `not_enough_workouts`.
  final String? reason;

  factory HabitAgeHabit.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeHabitFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeHabitToJson(this);
}

/// How much data the estimate's window holds.
@JsonSerializable()
class HabitAgeCoverage {
  const HabitAgeCoverage({
    required this.spanDays,
    required this.restingHr,
    required this.steps,
    required this.regularity,
    required this.sleep,
    required this.vo2maxWorkouts,
  });

  final int spanDays;
  final Coverage restingHr;
  final Coverage steps;
  final Coverage regularity;
  final Coverage sleep;
  final Coverage vo2maxWorkouts;

  factory HabitAgeCoverage.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeCoverageFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeCoverageToJson(this);
}

/// `GET /api/habit-age?date=YYYY-MM-DD`: the estimate of the Sunday on or
/// before the date, its six habits and why it may be withheld.
@JsonSerializable()
class HabitAgeWeek {
  const HabitAgeWeek({
    required this.asOf,
    required this.nextUpdate,
    required this.coverage,
    this.chronologicalAge,
    this.age,
    this.low,
    this.high,
    this.offsetYears,
    this.early = false,
    this.capped = false,
    this.changeFromLastWeek,
    this.pace,
    this.habits = const [],
    this.withheld,
  });

  /// The Sunday the estimate is for.
  final String asOf;

  /// The next Sunday, or while building the first Sunday an estimate can
  /// exist.
  final String nextUpdate;
  final int? chronologicalAge;

  /// The whole-year estimate and its range; null while withheld.
  final int? age;
  final int? low;
  final int? high;

  /// The unrounded change from [chronologicalAge].
  final double? offsetYears;

  /// True with fewer than 180 days of data.
  final bool early;

  /// True when a limit was reached, so the habit effects need not add up.
  final bool capped;

  /// Whole years against the Sunday before.
  final int? changeFromLastWeek;

  /// Years per year; null is unknown, not steady.
  final double? pace;

  /// The six habits, largest effect first; empty while withheld.
  final List<HabitAgeHabit> habits;
  final HabitAgeWithheld? withheld;
  final HabitAgeCoverage coverage;

  factory HabitAgeWeek.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeWeekFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeWeekToJson(this);
}
