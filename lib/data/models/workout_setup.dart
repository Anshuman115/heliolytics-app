import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/sport.dart';

part 'workout_setup.g.dart';

/// What the Ready screen lets the user set for one sport.
///
/// Every workout is free: it counts up until the user ends it. A sport keeps
/// its last setup on the phone, so the screen opens on the value left there.
@JsonSerializable()
class WorkoutSetup {
  const WorkoutSetup({this.outdoor = false, this.buzzAbove});

  /// Whether the session uses the phone's route and GPS distance.
  final bool outdoor;

  /// The strap buzzes when the heart rate stays above this many bpm; null is
  /// off.
  @JsonKey(includeIfNull: false)
  final int? buzzAbove;

  WorkoutSetup withOutdoor(bool outdoor) =>
      WorkoutSetup(outdoor: outdoor, buzzAbove: buzzAbove);

  /// A sport that records a route starts outdoors.
  factory WorkoutSetup.defaultsFor(Sport sport) =>
      WorkoutSetup(outdoor: sport.gps);

  factory WorkoutSetup.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSetupFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSetupToJson(this);
}
