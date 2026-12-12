import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'recovery_time.g.dart';

/// `GET /api/recovery-time`: the recovery the newest workout still needs.
///
/// The server computes the hours from the workout and serves [recovered] once
/// they run out. Every field but [dayKey] is null when no workout sets a
/// recovery.
@JsonSerializable()
class RecoveryTime {
  const RecoveryTime({
    required this.dayKey,
    this.hoursLeft,
    this.readyAt,
    this.workoutId,
    this.recovered,
    this.windowHours,
  });

  /// The Asia/Kolkata day the values are read for.
  final String dayKey;

  /// Hours of recovery left now.
  @JsonKey(includeIfNull: false)
  final int? hoursLeft;

  /// The instant the recovery is complete.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? readyAt;

  /// The workout whose recovery sets the current value.
  @JsonKey(includeIfNull: false)
  final String? workoutId;

  /// Length of the window in hours, which is the workout's recovery hours.
  @JsonKey(includeIfNull: false)
  final int? windowHours;

  /// True when the newest workout no longer needs recovery time; null when no
  /// workout sets a recovery.
  @JsonKey(includeIfNull: false)
  final bool? recovered;

  factory RecoveryTime.fromJson(Map<String, dynamic> json) =>
      _$RecoveryTimeFromJson(json);

  Map<String, dynamic> toJson() => _$RecoveryTimeToJson(this);
}
