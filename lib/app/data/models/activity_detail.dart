import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/utils/sport_labels.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';

part 'activity_detail.g.dart';

/// One heart-rate zone's dwell time. [zone] is the zone's ordinal; the screen
/// draws the zones in ascending order, one tile per zone.
@JsonSerializable()
class ActivityZone {
  const ActivityZone({required this.zone, required this.sec});

  final int zone;
  final int sec;

  factory ActivityZone.fromJson(Map<String, dynamic> json) =>
      _$ActivityZoneFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityZoneToJson(this);
}

/// One kilometre split.
@JsonSerializable()
class ActivitySplit {
  const ActivitySplit({required this.km, required this.sec});

  final int km;
  final int sec;

  factory ActivitySplit.fromJson(Map<String, dynamic> json) =>
      _$ActivitySplitFromJson(json);

  Map<String, dynamic> toJson() => _$ActivitySplitToJson(this);
}

/// One strength set, shaped like the live session's `set` event.
@JsonSerializable()
class ActivitySet {
  const ActivitySet({this.n, this.reps, this.kg, this.at});

  final int? n;
  final int? reps;
  final double? kg;
  @UtcDateTimeConverter()
  final DateTime? at;

  factory ActivitySet.fromJson(Map<String, dynamic> json) =>
      _$ActivitySetFromJson(json);

  Map<String, dynamic> toJson() => _$ActivitySetToJson(this);
}

/// One round's peak heart rate.
@JsonSerializable()
class ActivityRound {
  const ActivityRound({this.round, this.bpm});

  final int? round;
  final int? bpm;

  factory ActivityRound.fromJson(Map<String, dynamic> json) =>
      _$ActivityRoundFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityRoundToJson(this);
}

/// One workout with its recorded detail, from `GET /api/activities/{id}`.
@JsonSerializable()
class ActivityDetail {
  const ActivityDetail({
    required this.kind,
    required this.dayKey,
    required this.startedAt,
    required this.endedAt,
    required this.durationSec,
    required this.sportType,
    required this.sportName,
    required this.hasDetail,
    this.id,
    this.distanceM,
    this.calories,
    this.avgHr,
    this.maxHr,
    this.minHr,
    this.trainingLoad,
    this.trainingEffect,
    this.recoveryHours,
    this.zones = const <ActivityZone>[],
    this.splits,
    this.sets,
    this.rounds,
    this.source,
  });

  /// The server's row id; null until the route serves it.
  final String? id;
  @JsonKey(fromJson: ActivityKind.fromWire)
  final ActivityKind kind;
  final String dayKey;
  @UtcDateTimeConverter()
  final DateTime startedAt;
  @UtcDateTimeConverter()
  final DateTime endedAt;
  final int durationSec;
  final int sportType;
  @JsonKey(defaultValue: '')
  final String sportName;
  @JsonKey(defaultValue: false)
  final bool hasDetail;
  final int? distanceM;
  final int? calories;
  final int? avgHr;
  final int? maxHr;

  /// The workout's lowest heart rate. The design needs it for the chart's
  /// `MIN` label; the server example leaves it out, so it is optional.
  final int? minHr;

  /// Load in the app's units, as the Load metric shows it.
  final int? trainingLoad;

  /// Training effect, 0 to 5.
  final double? trainingEffect;

  /// Hours until recovered from this workout.
  final int? recoveryHours;

  /// The zones the workout spent time in, ascending.
  @JsonKey(defaultValue: <ActivityZone>[])
  final List<ActivityZone> zones;

  /// Per-kilometre splits, when the workout has a distance.
  final List<ActivitySplit>? splits;

  /// Strength sets, when the workout recorded them.
  final List<ActivitySet>? sets;

  /// Rounds, when the workout recorded them.
  final List<ActivityRound>? rounds;

  /// Where the workout came from: `recorded` or `auto`.
  final String? source;

  String get title => sportName.isEmpty ? sportLabel(sportType) : sportName;

  factory ActivityDetail.fromJson(Map<String, dynamic> json) =>
      _$ActivityDetailFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityDetailToJson(this);
}
