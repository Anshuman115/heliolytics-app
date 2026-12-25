import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/json_converters.dart';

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
  const ActivitySplit({required this.km, required this.sec, this.zone});

  final int km;
  final int sec;

  /// The heart-rate zone the split belongs to, 1 to 5, for its dot.
  @JsonKey(includeIfNull: false)
  final int? zone;

  factory ActivitySplit.fromJson(Map<String, dynamic> json) =>
      _$ActivitySplitFromJson(json);

  Map<String, dynamic> toJson() => _$ActivitySplitToJson(this);
}

/// The last similar workout this workout is compared with.
@JsonSerializable()
class ActivityCompare {
  const ActivityCompare({
    this.id,
    this.distanceM,
    this.paceDeltaSec,
    this.dayKey,
    this.avgHrDelta,
  });

  @JsonKey(includeIfNull: false)
  final String? id;

  /// The other workout's distance, in metres.
  @JsonKey(includeIfNull: false)
  final int? distanceM;

  /// This workout's average pace minus the other workout's, in seconds per
  /// kilometre; negative means this workout ran faster.
  @JsonKey(includeIfNull: false)
  final int? paceDeltaSec;

  /// The compared workout's day, for the `VS` card's date.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// This workout's average heart rate minus the other workout's, in bpm.
  @JsonKey(includeIfNull: false)
  final int? avgHrDelta;

  factory ActivityCompare.fromJson(Map<String, dynamic> json) =>
      _$ActivityCompareFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityCompareToJson(this);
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
    this.sportId,
    this.originalStart,
    this.originalEnd,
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
    this.source,
    this.steps,
    this.loadUsual,
    this.hrDropBpm,
    this.compareToLast,
    this.caloriesEstimated,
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

  /// The phone catalog sport id for phone-recorded and manual rows; null for
  /// strap and auto rows.
  @JsonKey(includeIfNull: false)
  final String? sportId;

  /// The raw recorded span, when the workout was trimmed before. Null on a
  /// workout whose served span is its recorded span.
  @JsonKey(includeIfNull: false)
  @UtcDateTimeConverter()
  final DateTime? originalStart;
  @JsonKey(includeIfNull: false)
  @UtcDateTimeConverter()
  final DateTime? originalEnd;

  final int? distanceM;
  final int? calories;
  final int? avgHr;
  final int? maxHr;

  /// The workout's lowest heart rate. The design needs it for the chart's
  /// `MIN` label; the server example leaves it out, so it is optional.
  final int? minHr;

  /// Load in the app's units, as the Load metric shows it, e.g. 9.6.
  @JsonKey(includeIfNull: false)
  final double? trainingLoad;

  /// Training effect, 0 to 5.
  final double? trainingEffect;

  /// Hours until recovered from this workout.
  final int? recoveryHours;

  /// The zones the workout spent time in, ascending.
  @JsonKey(defaultValue: <ActivityZone>[])
  final List<ActivityZone> zones;

  /// Per-kilometre splits, when the workout has a distance.
  final List<ActivitySplit>? splits;

  /// Where the workout came from: `recorded` or `auto`.
  final String? source;

  /// Steps taken during the workout; null when the workout has none.
  @JsonKey(includeIfNull: false)
  final int? steps;

  /// Load usual, the 30-day average load in the app's units. [trainingLoad]
  /// is only the workout's own load, so the usual range comes from here.
  @JsonKey(includeIfNull: false)
  final double? loadUsual;

  /// Heart rate drop in bpm from one minute before the end to one minute
  /// after it, sent as a positive number; null when there is no heart rate
  /// after the end.
  @JsonKey(includeIfNull: false)
  final int? hrDropBpm;

  /// The last similar workout this one compares with, for the `VS` row.
  @JsonKey(includeIfNull: false)
  final ActivityCompare? compareToLast;

  /// True when [calories] is an estimate rather than a reading.
  @JsonKey(includeIfNull: false)
  final bool? caloriesEstimated;

  String get title => activityTitle(
    sportType: sportType,
    sportName: sportName,
    sportId: sportId,
  );

  /// The catalog sport behind this detail, preferring [sportId].
  Sport? get sport => activitySport(sportType: sportType, sportId: sportId);

  /// The sport family behind this detail, preferring [sportId].
  SportFamily? get family => sport?.family;

  factory ActivityDetail.fromJson(Map<String, dynamic> json) =>
      _$ActivityDetailFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityDetailToJson(this);
}
