import 'package:json_annotation/json_annotation.dart';

part 'strap_readiness.g.dart';

/// The strap's own readiness score for one day, shown beside our score as a
/// labelled second opinion and never combined with it. Unset sub-scores are
/// null.
@JsonSerializable()
class StrapReadiness {
  const StrapReadiness({
    required this.dayKey,
    required this.score,
    this.sleepHrvMs,
    this.sleepRhrBpm,
    this.components,
  });

  final String dayKey;
  final int score;
  final int? sleepHrvMs;
  final int? sleepRhrBpm;
  final StrapReadinessComponents? components;

  factory StrapReadiness.fromJson(Map<String, dynamic> json) =>
      _$StrapReadinessFromJson(json);

  Map<String, dynamic> toJson() => _$StrapReadinessToJson(this);
}

/// The strap's four readiness sub-scores. Each one is null when the strap did
/// not record it.
@JsonSerializable()
class StrapReadinessComponents {
  const StrapReadinessComponents({
    this.hrv,
    this.skinTemp,
    this.restingHr,
    this.breathing,
  });

  final int? hrv;
  final int? skinTemp;
  final int? restingHr;
  final int? breathing;

  factory StrapReadinessComponents.fromJson(Map<String, dynamic> json) =>
      _$StrapReadinessComponentsFromJson(json);

  Map<String, dynamic> toJson() => _$StrapReadinessComponentsToJson(this);
}
