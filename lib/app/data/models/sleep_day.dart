import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'sleep_day.g.dart';

@JsonSerializable()
class SleepStagePoint {
  @UtcDateTimeConverter()
  final DateTime start;
  @UtcDateTimeConverter()
  final DateTime end;
  final int type;

  const SleepStagePoint({
    required this.start,
    required this.end,
    required this.type,
  });

  SleepStageKind get kind => SleepStageKind.fromType(type);

  factory SleepStagePoint.fromJson(Map<String, dynamic> json) =>
      _$SleepStagePointFromJson(json);

  Map<String, dynamic> toJson() => _$SleepStagePointToJson(this);
}

/// One sleep session from `GET /api/sleep`.
///
/// Stage intervals are half-open: the stage end is exclusive.
@JsonSerializable()
class SleepSession {
  const SleepSession({
    this.id,
    required this.startedAt,
    required this.endedAt,
    required this.score,
    required this.totalMins,
    required this.deepMins,
    required this.remMins,
    required this.lightMins,
    required this.wakeMins,
    required this.stagesTruncated,
    this.wakes,
    this.stages = const [],
  });

  /// The session's own id, as the adjust and delete routes name it. Null
  /// until the server sends it.
  @JsonKey(includeIfNull: false)
  final String? id;

  @UtcDateTimeConverter()
  final DateTime startedAt;
  @UtcDateTimeConverter()
  final DateTime endedAt;

  /// Null for naps: no score is fabricated.
  final int? score;
  final int totalMins;
  final int deepMins;
  final int remMins;
  final int lightMins;
  final int wakeMins;
  @JsonKey(defaultValue: false)
  final bool stagesTruncated;

  /// How many times the strap counted a short sleep. The count survives a
  /// missing or cut stage timeline, so the Night page shows it there too.
  /// Null until the server sends `wakes`.
  @JsonKey(includeIfNull: false)
  final int? wakes;
  @JsonKey(required: true)
  final List<SleepStagePoint> stages;

  factory SleepSession.fromJson(Map<String, dynamic> json) =>
      _$SleepSessionFromJson(json);

  Map<String, dynamic> toJson() => _$SleepSessionToJson(this);
}

@JsonSerializable()
class SleepDay {
  const SleepDay({required this.dayKey, this.main, this.naps = const []});

  final String dayKey;
  final SleepSession? main;
  @JsonKey(required: true, disallowNullValue: true)
  final List<SleepSession> naps;

  factory SleepDay.fromJson(Map<String, dynamic> json) =>
      _$SleepDayFromJson(json);

  Map<String, dynamic> toJson() => _$SleepDayToJson(this);
}

/// Huami sleep stage codes from 0x48 hypnogram.
enum SleepStageKind {
  light,
  deep,
  awake,
  rem,
  unknown;

  static SleepStageKind fromType(int type) {
    return switch (type) {
      4 => SleepStageKind.light,
      5 => SleepStageKind.deep,
      7 => SleepStageKind.awake,
      8 => SleepStageKind.rem,
      _ => SleepStageKind.unknown,
    };
  }

  String get label => switch (this) {
    SleepStageKind.light => 'Light',
    SleepStageKind.deep => 'Deep',
    SleepStageKind.awake => 'Awake',
    SleepStageKind.rem => 'REM',
    SleepStageKind.unknown => 'Unknown',
  };

  /// Y-band index: awake top → deep bottom.
  int get bandIndex => switch (this) {
    SleepStageKind.awake => 0,
    SleepStageKind.rem => 1,
    SleepStageKind.light => 2,
    SleepStageKind.deep => 3,
    SleepStageKind.unknown => 2,
  };
}
