import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'steps.g.dart';

/// The dot weight the server gives one day on the 30-day strip: met, close or
/// low against the day's goal. Absent until the server sends it.
enum StepsDayBand {
  @JsonValue('met')
  met,
  @JsonValue('close')
  close,
  @JsonValue('low')
  low;
}

/// One day of the 30-day step strip.
@JsonSerializable()
class StepsDayTotal {
  const StepsDayTotal({
    required this.dayKey,
    required this.steps,
    this.classification,
  });

  final String dayKey;
  final int steps;

  /// The server's dot weight for the 30-day strip; null until it is served.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final StepsDayBand? classification;

  factory StepsDayTotal.fromJson(Map<String, dynamic> json) =>
      _$StepsDayTotalFromJson(json);

  Map<String, dynamic> toJson() => _$StepsDayTotalToJson(this);
}

/// `GET /api/steps?date=YYYY-MM-DD`: the day's steps by local hour, the goal
/// and when it was met, the usual count by this hour and the last 30 days.
@JsonSerializable()
class StepsDay {
  const StepsDay({
    required this.dayKey,
    this.hourly = const [],
    this.goal,
    this.goalMetAt,
    this.usualByNow,
    this.totals30 = const [],
    this.asOfAt,
  });

  final String dayKey;

  /// Steps in each of the 24 local hours, from 00 to 23.
  final List<int> hourly;
  final int? goal;

  /// The instant the day's steps first reached [goal]; null when not met.
  @UtcDateTimeConverter()
  final DateTime? goalMetAt;

  /// The median steps of the last six weeks by this hour.
  final int? usualByNow;

  /// Daily totals, oldest first, ending with [dayKey].
  final List<StepsDayTotal> totals30;

  /// The last recorded minute of the day; null when nothing was recorded.
  @UtcDateTimeConverter()
  final DateTime? asOfAt;

  factory StepsDay.fromJson(Map<String, dynamic> json) =>
      _$StepsDayFromJson(json);

  Map<String, dynamic> toJson() => _$StepsDayToJson(this);
}
