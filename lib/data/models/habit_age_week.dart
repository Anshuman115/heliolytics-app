import 'package:json_annotation/json_annotation.dart';

part 'habit_age_week.g.dart';

/// One habit behind the week's age estimate and the input it measured.
@JsonSerializable()
class HabitAgeHabit {
  const HabitAgeHabit({
    required this.key,
    required this.label,
    this.effectYears,
    this.input,
    this.reason,
  });

  /// The habit's wire name, such as `sleep`.
  final String key;

  /// The row label the server chose, such as `Time asleep`.
  final String label;

  /// Years the habit adds to the estimate, negative when it takes years off.
  /// Zero when it changes nothing; null when the habit is withheld.
  @JsonKey(includeIfNull: false)
  final double? effectYears;

  /// The measured input as display text, such as `7h 12m`; null when the
  /// habit has no input.
  @JsonKey(includeIfNull: false)
  final String? input;

  /// Why the habit's effect is withheld, such as `More nights`; null when it
  /// has an effect.
  @JsonKey(includeIfNull: false)
  final String? reason;

  factory HabitAgeHabit.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeHabitFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeHabitToJson(this);
}

/// A count of worn days, full days or sleep nights against its minimum.
@JsonSerializable()
class HabitAgeCoverage {
  const HabitAgeCoverage({required this.n, required this.of});

  /// The count reached.
  final int n;

  /// The count the estimate needs.
  final int of;

  /// True once the count reaches its minimum.
  bool get isComplete => of > 0 && n >= of;

  factory HabitAgeCoverage.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeCoverageFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeCoverageToJson(this);
}

/// `GET /api/habit-age?weekStart=YYYY-MM-DD`: the week's age estimate, the six
/// habits behind it and the coverage that withholds it.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `habit-age` fixture.
@JsonSerializable()
class HabitAgeWeek {
  const HabitAgeWeek({
    required this.weekStart,
    this.age,
    this.low,
    this.high,
    this.pace,
    this.habits = const [],
    this.withheld,
    this.nextUpdate,
    this.wornDays,
    this.fullDays,
    this.sleepNights,
  });

  /// The first day of the week the estimate covers, a Monday.
  final String weekStart;

  /// The week's age estimate in years; null while it is withheld.
  @JsonKey(includeIfNull: false)
  final double? age;

  /// The likely low end of the estimate; null while it is withheld.
  @JsonKey(includeIfNull: false)
  final double? low;

  /// The likely high end of the estimate; null while it is withheld.
  @JsonKey(includeIfNull: false)
  final double? high;

  /// The pace of aging in years per year. Below 1 is slower than a year a
  /// year, above 1 faster; null while the estimate is withheld.
  @JsonKey(includeIfNull: false)
  final double? pace;

  /// The six habits behind the estimate, in the order the screen draws them.
  @JsonKey(defaultValue: <HabitAgeHabit>[])
  final List<HabitAgeHabit> habits;

  /// Why the estimate is withheld: `building`, `not_enough_data` or
  /// `needs_profile`; null when the week has an estimate.
  final String? withheld;

  /// The day the next estimate arrives, `YYYY-MM-DD`.
  @JsonKey(includeIfNull: false)
  final String? nextUpdate;

  /// Days of wear counted against the days the estimate needs.
  @JsonKey(includeIfNull: false)
  final HabitAgeCoverage? wornDays;

  /// Full days counted against the full days the estimate needs.
  @JsonKey(includeIfNull: false)
  final HabitAgeCoverage? fullDays;

  /// Sleep nights counted against the nights the estimate needs.
  @JsonKey(includeIfNull: false)
  final HabitAgeCoverage? sleepNights;

  /// True when the week carries an age estimate.
  bool get hasEstimate => age != null;

  factory HabitAgeWeek.fromJson(Map<String, dynamic> json) =>
      _$HabitAgeWeekFromJson(json);

  Map<String, dynamic> toJson() => _$HabitAgeWeekToJson(this);
}
