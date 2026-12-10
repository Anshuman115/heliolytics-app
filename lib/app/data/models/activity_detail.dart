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
    this.calories,
    this.avgHr,
    this.maxHr,
    this.minHr,
    this.zones = const <ActivityZone>[],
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
  final int? calories;
  final int? avgHr;
  final int? maxHr;
  final int? minHr;

  /// The zones the workout spent time in, ascending.
  @JsonKey(defaultValue: <ActivityZone>[])
  final List<ActivityZone> zones;

  String get title => sportName.isEmpty ? sportLabel(sportType) : sportName;

  factory ActivityDetail.fromJson(Map<String, dynamic> json) =>
      _$ActivityDetailFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityDetailToJson(this);
}
