import 'package:json_annotation/json_annotation.dart';

part 'week_summary.g.dart';

/// One day of `GET /api/week-summary`: steps, goal, active minutes, workouts
/// and the clock time sleep began.
@JsonSerializable()
class WeekSummaryDay {
  const WeekSummaryDay({
    required this.dayKey,
    required this.recorded,
    this.steps,
    this.goalMet,
    this.activeMin,
    this.workouts,
    this.asleepAfter,
  });

  /// The Asia/Kolkata day.
  final String dayKey;

  /// True when the day has recorded data behind it.
  final bool recorded;

  /// The day's steps; null on a day without a reading.
  final int? steps;

  /// True when the day reached the step goal; null when there is no steps
  /// total to compare against the goal.
  final bool? goalMet;

  /// Active minutes the server counted for the day.
  final int? activeMin;

  /// Recorded workouts that day.
  final int? workouts;

  /// The local clock time sleep began, `HH:MM`; null when the night has no
  /// recorded sleep.
  final String? asleepAfter;

  factory WeekSummaryDay.fromJson(Map<String, dynamic> json) =>
      _$WeekSummaryDayFromJson(json);

  Map<String, dynamic> toJson() => _$WeekSummaryDayToJson(this);
}

/// The previous week's totals.
@JsonSerializable()
class WeekSummaryLastWeek {
  const WeekSummaryLastWeek({this.steps, this.activeMin, this.workouts});

  final int? steps;
  final int? activeMin;
  final int? workouts;

  factory WeekSummaryLastWeek.fromJson(Map<String, dynamic> json) =>
      _$WeekSummaryLastWeekFromJson(json);

  Map<String, dynamic> toJson() => _$WeekSummaryLastWeekToJson(this);
}

/// `GET /api/week-summary?weekStart=YYYY-MM-DD`: the seven days from
/// [weekStart], the previous week's totals and the busiest day.
@JsonSerializable()
class WeekSummary {
  const WeekSummary({
    required this.weekStart,
    this.days = const [],
    this.lastWeek,
    this.busiestDay,
  });

  /// The first day of the week, a Monday.
  final String weekStart;

  /// The week's days, oldest first, from [weekStart].
  final List<WeekSummaryDay> days;

  /// The previous week's totals; null when the server has no totals for it.
  @JsonKey(includeIfNull: false)
  final WeekSummaryLastWeek? lastWeek;

  /// The dayKey of the day with the most steps.
  final String? busiestDay;

  factory WeekSummary.fromJson(Map<String, dynamic> json) =>
      _$WeekSummaryFromJson(json);

  Map<String, dynamic> toJson() => _$WeekSummaryToJson(this);
}
