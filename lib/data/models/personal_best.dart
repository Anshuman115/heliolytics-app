import 'package:json_annotation/json_annotation.dart';

part 'personal_best.g.dart';

enum BestKind {
  longestRun,
  fastest1k,
  fastest5k,
  fastest10k,
  heaviestLift,
  mostSteps,
}

/// One of the bests `GET /api/bests` serves.
@JsonSerializable()
class PersonalBest {
  const PersonalBest({
    required this.kind,
    required this.value,
    required this.unit,
    required this.dayKey,
    this.activityId,
    this.label,
  });

  final BestKind kind;

  /// Metres, seconds, kilograms or steps, as [unit] says.
  final num value;
  final String unit;
  final String dayKey;

  /// Null for most steps, which belongs to a day.
  final String? activityId;

  /// The exercise of a lift.
  final String? label;

  factory PersonalBest.fromJson(Map<String, dynamic> json) =>
      _$PersonalBestFromJson(json);

  Map<String, dynamic> toJson() => _$PersonalBestToJson(this);
}

/// The whole `GET /api/bests` reply.
@JsonSerializable(explicitToJson: true)
class PersonalBests {
  const PersonalBests({required this.bests});

  final List<PersonalBest> bests;

  factory PersonalBests.fromJson(Map<String, dynamic> json) =>
      _$PersonalBestsFromJson(json);

  Map<String, dynamic> toJson() => _$PersonalBestsToJson(this);
}
