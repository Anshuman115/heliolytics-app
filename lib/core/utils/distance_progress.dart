import 'dart:math' as math;

/// The whole-kilometre figures a live distance screen draws from the distance
/// done and the goal.
class DistanceProgress {
  const DistanceProgress({required this.distanceM, required this.goalM});

  /// Metres done, or null before the phone has a distance.
  final int? distanceM;

  /// The distance goal in metres, or null without one.
  final int? goalM;

  /// Whole kilometres done, as OpenPencil's "KM 4 OF 8" counts them.
  int get kmDone => (distanceM ?? 0) ~/ 1000;

  /// Whole kilometres in the goal, or null without a distance goal.
  int? get kmGoal {
    final goal = goalM;
    return goal == null ? null : goal ~/ 1000;
  }

  /// Metres left of the goal, or null without a distance goal.
  int? get kmToGoM {
    final goal = goalM;
    if (goal == null) return null;
    return math.max(0, goal - (distanceM ?? 0));
  }

  /// How much of the goal is done, from 0 to 1, or null without a goal.
  double? get progress {
    final goal = goalM;
    if (goal == null || goal <= 0) return null;
    return ((distanceM ?? 0) / goal).clamp(0.0, 1.0);
  }
}
