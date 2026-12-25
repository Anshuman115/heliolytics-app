import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';

class MockGoalsService extends Mock implements GoalsService {}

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
