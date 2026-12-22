import 'package:json_annotation/json_annotation.dart';

part 'recovery_baseline.g.dart';

/// The 30-day readiness baseline for one day: the average score and how many
/// nights it was scored over. [average] is null when no night is scored yet.
@JsonSerializable()
class RecoveryBaseline {
  const RecoveryBaseline({this.average, required this.nightsScored});

  final int? average;
  final int nightsScored;

  factory RecoveryBaseline.fromJson(Map<String, dynamic> json) =>
      _$RecoveryBaselineFromJson(json);

  Map<String, dynamic> toJson() => _$RecoveryBaselineToJson(this);
}
