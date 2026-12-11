import 'package:json_annotation/json_annotation.dart';

part 'rewards.g.dart';

/// The six personal bests the Goals and bests page draws, in its order.
enum BestKind {
  @JsonValue('fastest1k')
  fastest1k,
  @JsonValue('fastest5k')
  fastest5k,
  @JsonValue('fastest10k')
  fastest10k,
  @JsonValue('longestRun')
  longestRun,
  @JsonValue('heaviestLift')
  heaviestLift,
  @JsonValue('mostSteps')
  mostSteps,
}

/// This week's workouts against the weekly goal.
@JsonSerializable()
class RewardsWeek {
  const RewardsWeek({
    required this.count,
    required this.goal,
    this.days = const [],
  });

  /// Workouts recorded since the week's Monday.
  final int count;

  /// The weekly workout goal.
  final int goal;

  /// The day keys with a workout, oldest first.
  final List<String> days;

  factory RewardsWeek.fromJson(Map<String, dynamic> json) =>
      _$RewardsWeekFromJson(json);

  Map<String, dynamic> toJson() => _$RewardsWeekToJson(this);
}

/// Consecutive weeks that met the weekly goal.
@JsonSerializable()
class RewardsStreak {
  const RewardsStreak({
    required this.current,
    this.best,
    this.weeks = const [],
  });

  /// Weeks in the run that ends with the last completed week.
  final int current;

  /// The longest run on record; null when no week has met the goal yet.
  @JsonKey(includeIfNull: false)
  final int? best;

  /// The Monday of each week that met the goal, oldest first.
  final List<String> weeks;

  factory RewardsStreak.fromJson(Map<String, dynamic> json) =>
      _$RewardsStreakFromJson(json);

  Map<String, dynamic> toJson() => _$RewardsStreakToJson(this);
}

/// One personal best. The value's meaning follows [kind]: seconds for the
/// fastest distances, metres for a run, kilograms for a lift and steps for a
/// day.
@JsonSerializable()
class PersonalBest {
  const PersonalBest({
    this.kind,
    this.value,
    this.unit,
    this.dayKey,
    this.activityId,
    this.label,
  });

  /// Which best this is; null for a kind the app does not draw yet.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final BestKind? kind;

  /// The best value; null until this best is set.
  @JsonKey(includeIfNull: false)
  final int? value;

  /// The unit [value] is counted in.
  @JsonKey(includeIfNull: false)
  final String? unit;

  /// The day the best was recorded.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// The workout the best came from, for opening it.
  @JsonKey(includeIfNull: false)
  final String? activityId;

  /// A short word about the best; a heaviest lift sends its exercise.
  @JsonKey(includeIfNull: false)
  final String? label;

  /// True when this best has a value to show.
  bool get isSet => value != null;

  factory PersonalBest.fromJson(Map<String, dynamic> json) =>
      _$PersonalBestFromJson(json);

  Map<String, dynamic> toJson() => _$PersonalBestToJson(this);
}

/// The badge closest to being earned.
@JsonSerializable()
class NextBadge {
  const NextBadge({
    required this.id,
    required this.have,
    required this.need,
    this.unit,
  });

  /// The badge's catalog id.
  final String id;

  /// The count already reached.
  final int have;

  /// The count the badge asks for.
  final int need;

  /// What is counted, such as workouts, so the badge reads "50 workouts".
  @JsonKey(includeIfNull: false)
  final String? unit;

  /// How many more the badge needs.
  int get remaining => need - have;

  factory NextBadge.fromJson(Map<String, dynamic> json) =>
      _$NextBadgeFromJson(json);

  Map<String, dynamic> toJson() => _$NextBadgeToJson(this);
}

/// How many badges are earned out of all of them.
@JsonSerializable()
class BadgeProgress {
  const BadgeProgress({required this.earned, required this.total});

  final int earned;
  final int total;

  factory BadgeProgress.fromJson(Map<String, dynamic> json) =>
      _$BadgeProgressFromJson(json);

  Map<String, dynamic> toJson() => _$BadgeProgressToJson(this);
}

/// `GET /api/rewards`: this week against its goal, the weekly streak, every
/// personal best, the next badge and the badge count.
@JsonSerializable()
class Rewards {
  const Rewards({
    required this.week,
    required this.streak,
    this.bests = const [],
    this.nextBadge,
    required this.badges,
  });

  final RewardsWeek week;
  final RewardsStreak streak;
  final List<PersonalBest> bests;

  /// The badge closest to being earned; null when every badge is earned.
  @JsonKey(includeIfNull: false)
  final NextBadge? nextBadge;

  final BadgeProgress badges;

  /// The best of [kind], or null when the server has not set that best.
  PersonalBest? best(BestKind kind) {
    for (final best in bests) {
      if (best.kind == kind) return best;
    }
    return null;
  }

  /// How many of the six bests hold a value.
  int get bestsSet =>
      BestKind.values.where((kind) => best(kind)?.isSet ?? false).length;

  factory Rewards.fromJson(Map<String, dynamic> json) =>
      _$RewardsFromJson(json);

  Map<String, dynamic> toJson() => _$RewardsToJson(this);
}
