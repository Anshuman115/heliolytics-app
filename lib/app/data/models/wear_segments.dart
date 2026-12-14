import 'package:json_annotation/json_annotation.dart';

part 'wear_segments.g.dart';

/// One run of a wear state inside a day, from the strap's activity minutes.
@JsonSerializable()
class WearSegment {
  const WearSegment({
    required this.start,
    required this.end,
    required this.state,
  });

  /// Start time of day, as `HH:mm`.
  final String start;

  /// End time of day, as `HH:mm`.
  final String end;

  /// `worn`, `charging` or `off`.
  final String state;

  factory WearSegment.fromJson(Map<String, dynamic> json) =>
      _$WearSegmentFromJson(json);

  Map<String, dynamic> toJson() => _$WearSegmentToJson(this);
}

/// `GET /api/wear-segments?date=YYYY-MM-DD`: one day's wear segments with the
/// worn minutes and the partial flag the server derives over them.
@JsonSerializable()
class WearSegmentsDay {
  const WearSegmentsDay({
    required this.dayKey,
    this.wornMin = 0,
    this.partial = false,
    this.thresholdMin,
    this.segments = const <WearSegment>[],
  });

  final String dayKey;

  /// Minutes worn that day.
  final int wornMin;

  /// True when worn time is below the scoring floor.
  final bool partial;

  /// The scoring floor in minutes; null when the server did not send it.
  @JsonKey(includeIfNull: false)
  final int? thresholdMin;

  final List<WearSegment> segments;

  factory WearSegmentsDay.fromJson(Map<String, dynamic> json) =>
      _$WearSegmentsDayFromJson(json);

  Map<String, dynamic> toJson() => _$WearSegmentsDayToJson(this);
}
