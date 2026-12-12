import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'rewards.g.dart';

/// The groups the badge page draws, in its order.
enum BadgeGroup {
  @JsonValue('firsts')
  firsts,
  @JsonValue('milestones')
  milestones,
  @JsonValue('streaks')
  streaks,
}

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
  mostSteps;

  /// The value the API carries for this kind, the same one JSON uses.
  String get wire => _$BestKindEnumMap[this]!;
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
    this.how,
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

  /// One line on how the best is measured, as its sheet draws it.
  @JsonKey(includeIfNull: false)
  final String? how;

  /// True when this best has a value to show.
  bool get isSet => value != null;

  factory PersonalBest.fromJson(Map<String, dynamic> json) =>
      _$PersonalBestFromJson(json);

  Map<String, dynamic> toJson() => _$PersonalBestToJson(this);
}

/// One badge of `GET /api/badges`: its catalog id, group, progress and the
/// time it was earned.
@JsonSerializable()
class Badge {
  const Badge({
    required this.id,
    required this.group,
    this.earnedAt,
    this.have,
    this.need,
    this.unit,
    this.name,
    this.how,
    this.icon,
    this.label,
    this.measuredBy,
  });

  /// The badge's catalog id.
  final String id;

  /// The group it is drawn under, such as firsts; null for a group the app
  /// does not draw yet, so one unknown group never fails the whole list.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final BadgeGroup? group;

  /// When it was earned; null while it is still locked.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? earnedAt;

  /// The count already reached; null when the badge is earned.
  @JsonKey(includeIfNull: false)
  final int? have;

  /// The count the badge asks for; null when the badge is earned.
  @JsonKey(includeIfNull: false)
  final int? need;

  /// What is counted, such as runs.
  @JsonKey(includeIfNull: false)
  final String? unit;

  /// The badge's catalog name, such as "First 5 km run".
  @JsonKey(includeIfNull: false)
  final String? name;

  /// One line on how the badge is earned.
  @JsonKey(includeIfNull: false)
  final String? how;

  /// The lucide icon key drawn on the chip, such as `footprints`.
  @JsonKey(includeIfNull: false)
  final String? icon;

  /// Chip text drawn instead of an icon, such as `100×`.
  @JsonKey(includeIfNull: false)
  final String? label;

  /// How the badge is measured, such as "Measured by phone GPS"; only badges
  /// that need the phone's GPS carry one.
  @JsonKey(includeIfNull: false)
  final String? measuredBy;

  /// True once the badge was earned.
  bool get isEarned => earnedAt != null;

  /// How the badge chip is drawn: earned for an earned badge, close for one
  /// started but not reached, locked for everything else.
  BadgeChipState get chipState {
    if (isEarned) return BadgeChipState.earned;
    final have = this.have;
    final need = this.need;
    if (have != null && need != null && have > 0 && have < need) {
      return BadgeChipState.close;
    }
    return BadgeChipState.locked;
  }

  factory Badge.fromJson(Map<String, dynamic> json) => _$BadgeFromJson(json);

  Map<String, dynamic> toJson() => _$BadgeToJson(this);
}

/// How a badge chip is drawn, as the badge page legend names it.
enum BadgeChipState { earned, close, locked }

/// `GET /api/badges`: every badge with its group and progress.
@JsonSerializable()
class Badges {
  const Badges({this.badges = const []});

  final List<Badge> badges;

  /// The badges of [group], in the order the server sent them; badges of a
  /// group the app does not draw are left to [progress].
  List<Badge> inGroup(BadgeGroup group) =>
      badges.where((badge) => badge.group == group).toList();

  /// How many badges are earned out of all of them.
  BadgeProgress get progress => BadgeProgress(
    earned: badges.where((badge) => badge.isEarned).length,
    total: badges.length,
  );

  factory Badges.fromJson(Map<String, dynamic> json) => _$BadgesFromJson(json);

  Map<String, dynamic> toJson() => _$BadgesToJson(this);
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
