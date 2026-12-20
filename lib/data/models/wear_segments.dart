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
///
/// A gap between two segments is "no wear evidence", not off wrist. A segment
/// that runs to midnight ends at `24:00`.
@JsonSerializable()
class WearSegmentsDay {
  const WearSegmentsDay({
    required this.dayKey,
    this.wornMin,
    this.partial = false,
    this.thresholdMin,
    this.segments = const <WearSegment>[],
  });

  final String dayKey;

  /// Minutes worn that day. Null when the day has no usable minute; 0 when
  /// every usable minute is off or charging. Null stays in the JSON.
  final int? wornMin;

  /// True when [wornMin] is null or below the scoring floor.
  final bool partial;

  /// The scoring floor in minutes; null when the server did not send it.
  @JsonKey(includeIfNull: false)
  final int? thresholdMin;

  final List<WearSegment> segments;

  factory WearSegmentsDay.fromJson(Map<String, dynamic> json) =>
      _$WearSegmentsDayFromJson(json);

  Map<String, dynamic> toJson() => _$WearSegmentsDayToJson(this);
}

/// `GET /api/wear-segments?from=&to=`: the days of the range, oldest first.
@JsonSerializable()
class WearSegmentsRange {
  const WearSegmentsRange({this.days = const <WearSegmentsDay>[]});

  final List<WearSegmentsDay> days;

  factory WearSegmentsRange.fromJson(Map<String, dynamic> json) =>
      _$WearSegmentsRangeFromJson(json);

  Map<String, dynamic> toJson() => _$WearSegmentsRangeToJson(this);
}
