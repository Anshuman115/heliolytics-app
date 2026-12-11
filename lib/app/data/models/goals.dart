import 'package:json_annotation/json_annotation.dart';

part 'goals.g.dart';

/// The five goals the Goals sheet edits, in the order Pen draws them.
enum GoalKind { steps, sleepMin, activeHours, workoutsPerWeek, activeKcal }

/// One goal's allowed range and the amount the slider moves by.
@JsonSerializable()
class GoalLimit {
  const GoalLimit({required this.min, required this.max, required this.step});

  final int min;
  final int max;
  final int step;

  /// True when [value] sits inside the range the server allows.
  bool allows(int value) => value >= min && value <= max;

  factory GoalLimit.fromJson(Map<String, dynamic> json) =>
      _$GoalLimitFromJson(json);

  Map<String, dynamic> toJson() => _$GoalLimitToJson(this);
}

/// Every goal's range, so the sheet can draw a slider for each without a
/// second read.
@JsonSerializable()
class GoalLimits {
  const GoalLimits({
    required this.steps,
    required this.sleepMin,
    required this.activeHours,
    required this.workoutsPerWeek,
    required this.activeKcal,
  });

  final GoalLimit steps;
  final GoalLimit sleepMin;
  final GoalLimit activeHours;
  final GoalLimit workoutsPerWeek;
  final GoalLimit activeKcal;

  GoalLimit of(GoalKind kind) => switch (kind) {
    GoalKind.steps => steps,
    GoalKind.sleepMin => sleepMin,
    GoalKind.activeHours => activeHours,
    GoalKind.workoutsPerWeek => workoutsPerWeek,
    GoalKind.activeKcal => activeKcal,
  };

  factory GoalLimits.fromJson(Map<String, dynamic> json) =>
      _$GoalLimitsFromJson(json);

  Map<String, dynamic> toJson() => _$GoalLimitsToJson(this);
}

/// The values the last 30 days suggest for each goal.
@JsonSerializable()
class GoalSuggestions {
  const GoalSuggestions({
    this.steps,
    this.sleepMin,
    this.activeHours,
    this.workoutsPerWeek,
    this.activeKcal,
  });

  /// Each goal's suggestion; null when the last 30 days hold nothing to
  /// suggest it from.
  @JsonKey(includeIfNull: false)
  final int? steps;
  @JsonKey(includeIfNull: false)
  final int? sleepMin;
  @JsonKey(includeIfNull: false)
  final int? activeHours;
  @JsonKey(includeIfNull: false)
  final int? workoutsPerWeek;
  @JsonKey(includeIfNull: false)
  final int? activeKcal;

  int? of(GoalKind kind) => switch (kind) {
    GoalKind.steps => steps,
    GoalKind.sleepMin => sleepMin,
    GoalKind.activeHours => activeHours,
    GoalKind.workoutsPerWeek => workoutsPerWeek,
    GoalKind.activeKcal => activeKcal,
  };

  factory GoalSuggestions.fromJson(Map<String, dynamic> json) =>
      _$GoalSuggestionsFromJson(json);

  Map<String, dynamic> toJson() => _$GoalSuggestionsToJson(this);
}

/// The five targets as one value, which is also what `PUT /api/goals` writes.
@JsonSerializable()
class GoalTargets {
  const GoalTargets({
    required this.steps,
    required this.sleepMin,
    required this.activeHours,
    required this.workoutsPerWeek,
    required this.activeKcal,
  });

  final int steps;
  final int sleepMin;
  final int activeHours;
  final int workoutsPerWeek;
  final int activeKcal;

  int value(GoalKind kind) => switch (kind) {
    GoalKind.steps => steps,
    GoalKind.sleepMin => sleepMin,
    GoalKind.activeHours => activeHours,
    GoalKind.workoutsPerWeek => workoutsPerWeek,
    GoalKind.activeKcal => activeKcal,
  };

  factory GoalTargets.fromJson(Map<String, dynamic> json) =>
      _$GoalTargetsFromJson(json);

  Map<String, dynamic> toJson() => _$GoalTargetsToJson(this);
}

/// `GET /api/goals`: the saved goals, each one's range and the values the last
/// 30 days suggest.
@JsonSerializable()
class Goals {
  const Goals({
    required this.limits,
    this.steps,
    this.sleepMin,
    this.activeHours,
    this.workoutsPerWeek,
    this.activeKcal,
    this.suggested,
  });

  /// Each saved goal; null until the person sets that goal.
  @JsonKey(includeIfNull: false)
  final int? steps;
  @JsonKey(includeIfNull: false)
  final int? sleepMin;
  @JsonKey(includeIfNull: false)
  final int? activeHours;
  @JsonKey(includeIfNull: false)
  final int? workoutsPerWeek;
  @JsonKey(includeIfNull: false)
  final int? activeKcal;

  /// Every goal's range, sent whether or not the goals are set.
  final GoalLimits limits;

  /// The 30-day suggestions; null when the server has none.
  @JsonKey(includeIfNull: false)
  final GoalSuggestions? suggested;

  int? value(GoalKind kind) => switch (kind) {
    GoalKind.steps => steps,
    GoalKind.sleepMin => sleepMin,
    GoalKind.activeHours => activeHours,
    GoalKind.workoutsPerWeek => workoutsPerWeek,
    GoalKind.activeKcal => activeKcal,
  };

  GoalLimit limit(GoalKind kind) => limits.of(kind);

  int? suggestion(GoalKind kind) => suggested?.of(kind);

  bool get isSet => targets != null;

  /// The saved goals together, or null while any goal is still unset.
  GoalTargets? get targets {
    final steps = this.steps;
    final sleepMin = this.sleepMin;
    final activeHours = this.activeHours;
    final workoutsPerWeek = this.workoutsPerWeek;
    final activeKcal = this.activeKcal;
    if (steps == null ||
        sleepMin == null ||
        activeHours == null ||
        workoutsPerWeek == null ||
        activeKcal == null) {
      return null;
    }
    return GoalTargets(
      steps: steps,
      sleepMin: sleepMin,
      activeHours: activeHours,
      workoutsPerWeek: workoutsPerWeek,
      activeKcal: activeKcal,
    );
  }

  factory Goals.fromJson(Map<String, dynamic> json) => _$GoalsFromJson(json);

  Map<String, dynamic> toJson() => _$GoalsToJson(this);
}
