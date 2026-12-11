import 'package:json_annotation/json_annotation.dart';

part 'interval_plan.g.dart';

/// One saved interval plan from `GET /api/workout-plans`.
///
/// A plan is either distance based ([repDistanceM]) or time based ([repSec]).
/// The other is null.
@JsonSerializable()
class IntervalPlan {
  const IntervalPlan({
    required this.id,
    required this.name,
    required this.reps,
    required this.restSec,
    required this.sportId,
    this.repDistanceM,
    this.repSec,
  });

  /// The server's plan id; empty for a plan the phone has not saved yet.
  final String id;

  /// The name the Ready screen shows on the plan chip.
  final String name;

  /// Reps in the plan.
  final int reps;

  /// The distance of each rep in metres, when the plan is distance based.
  final int? repDistanceM;

  /// The time of each rep in seconds, when the plan is time based.
  final int? repSec;

  /// Rest after each rep in seconds.
  final int restSec;

  /// The sport the plan belongs to.
  final String sportId;

  factory IntervalPlan.fromJson(Map<String, dynamic> json) =>
      _$IntervalPlanFromJson(json);

  Map<String, dynamic> toJson() => _$IntervalPlanToJson(this);
}
