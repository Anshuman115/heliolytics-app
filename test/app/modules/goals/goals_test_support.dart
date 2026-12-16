import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';

/// The day the Goals and bests page runs on: Saturday 5 December 2026, so
/// today rings the sixth of the week's seven days.
const String goalsToday = '2026-12-05';

/// The Monday of the week that holds [goalsToday].
const String goalsMonday = '2026-11-30';

/// The week starts that met the weekly goal, oldest first.
const List<String> goalsStreakWeeks = [
  '2026-09-14',
  '2026-09-21',
  '2026-10-05',
  '2026-10-19',
  '2026-10-26',
  '2026-11-02',
  '2026-11-09',
  '2026-11-16',
  '2026-11-23',
];

class MockGoalsService extends Mock implements GoalsService {}

class MockRewardsService extends Mock implements RewardsService {}

class MockNotesService extends Mock implements NotesService {}

const GoalLimits _limits = GoalLimits(
  steps: GoalLimit(min: 1000, max: 50000, step: 500),
  sleepMin: GoalLimit(min: 300, max: 720, step: 15),
  activeHours: GoalLimit(min: 1, max: 24, step: 1),
  workoutsPerWeek: GoalLimit(min: 1, max: 14, step: 1),
  activeKcal: GoalLimit(min: 100, max: 2000, step: 50),
);

const GoalSuggestions _suggested = GoalSuggestions(
  steps: 10000,
  sleepMin: 465,
  activeHours: 10,
  workoutsPerWeek: 4,
  activeKcal: 450,
);

/// Stored goals with the 30-day suggestions; pass null for a goal to leave it
/// unset.
Goals goals({
  int? steps = 11000,
  int? sleepMin = 465,
  int? activeHours = 10,
  int? workoutsPerWeek = 4,
  int? activeKcal = 400,
  GoalSuggestions? suggested = _suggested,
}) => Goals(
  limits: _limits,
  steps: steps,
  sleepMin: sleepMin,
  activeHours: activeHours,
  workoutsPerWeek: workoutsPerWeek,
  activeKcal: activeKcal,
  suggested: suggested,
);

/// A person with no goals stored yet.
Goals noGoals({GoalSuggestions? suggested = _suggested}) => goals(
  steps: null,
  sleepMin: null,
  activeHours: null,
  workoutsPerWeek: null,
  activeKcal: null,
  suggested: suggested,
);

PersonalBest bestEntry(
  BestKind kind,
  int value, {
  String unit = 'steps',
  String dayKey = '2026-12-02',
  String? label,
  String? how,
}) => PersonalBest(
  kind: kind,
  value: value,
  unit: unit,
  dayKey: dayKey,
  label: label,
  how: how,
);

/// Five of the six bests set, as the OpenPencil frame draws them.
List<PersonalBest> fiveBests() => [
  bestEntry(BestKind.fastest1k, 298, unit: 's'),
  bestEntry(BestKind.fastest5k, 1600, unit: 's'),
  bestEntry(BestKind.longestRun, 8200, unit: 'm'),
  bestEntry(BestKind.heaviestLift, 80, unit: 'kg', label: 'Squat'),
  bestEntry(BestKind.mostSteps, 18420),
];

/// This week's rewards, the streak and the five bests.
Rewards rewards({
  int count = 3,
  int goal = 4,
  List<String> days = const ['2026-11-30', '2026-12-02', '2026-12-04'],
  int current = 6,
  int? bestStreak = 9,
  List<String> weeks = goalsStreakWeeks,
  List<PersonalBest>? bests,
  NextBadge? nextBadge = const NextBadge(
    id: 'runs50',
    have: 42,
    need: 50,
    unit: 'workouts',
  ),
  int earned = 9,
  int total = 24,
}) => Rewards(
  week: RewardsWeek(count: count, goal: goal, days: days),
  streak: RewardsStreak(current: current, best: bestStreak, weeks: weeks),
  bests: bests ?? fiveBests(),
  nextBadge: nextBadge,
  badges: BadgeProgress(earned: earned, total: total),
);
