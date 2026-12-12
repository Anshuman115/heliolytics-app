import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'sleep_times.g.dart';

/// Minutes per stage the server counts for one session, from
/// `GET /api/sleep/{id}`.
@JsonSerializable()
class SleepStageMinutes {
  const SleepStageMinutes({
    required this.deep,
    required this.rem,
    required this.light,
    required this.wake,
  });

  final int deep;
  final int rem;
  final int light;
  final int wake;

  factory SleepStageMinutes.fromJson(Map<String, dynamic> json) =>
      _$SleepStageMinutesFromJson(json);

  Map<String, dynamic> toJson() => _$SleepStageMinutesToJson(this);
}

/// One session the Sleep times screen trims, from `GET /api/sleep/{id}` and
/// the answer to `PATCH /api/sleep/{id}`.
///
/// The server recomputes the score, the efficiency and the stage minutes from
/// the edited times; heart rate stays as recorded. Every field is nullable
/// because demo mode answers a write with an empty object.
@JsonSerializable()
class SleepTimes {
  const SleepTimes({
    this.id,
    this.dayKey,
    this.nap = false,
    this.start,
    this.end,
    this.originalStart,
    this.originalEnd,
    this.edited = false,
    this.score,
    this.efficiencyPct,
    this.stageMin,
  });

  @JsonKey(includeIfNull: false)
  final String? id;

  /// The day the session belongs to, for the screen's date line.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// True for a nap, so the screen calls it Nap times.
  @JsonKey(defaultValue: false)
  final bool nap;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? start;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? end;

  /// The strap's own times. Using them puts [edited] back to false.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? originalStart;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? originalEnd;

  /// True once the times no longer match the strap's.
  @JsonKey(defaultValue: false)
  final bool edited;
  @JsonKey(includeIfNull: false)
  final int? score;
  @JsonKey(includeIfNull: false)
  final int? efficiencyPct;
  @JsonKey(includeIfNull: false)
  final SleepStageMinutes? stageMin;

  /// The time from [start] to [end] in minutes; null while either is missing
  /// or the end is not after the start.
  int? get durationMin {
    final from = start;
    final to = end;
    if (from == null || to == null) return null;
    final minutes = to.difference(from).inMinutes;
    return minutes > 0 ? minutes : null;
  }

  factory SleepTimes.fromJson(Map<String, dynamic> json) =>
      _$SleepTimesFromJson(json);

  Map<String, dynamic> toJson() => _$SleepTimesToJson(this);
}

/// `PATCH /api/sleep/{id}`: the trimmed times the server recomputes from.
/// Invalid times answer 4xx with a server message.
@JsonSerializable()
class SleepTimesUpdate {
  const SleepTimesUpdate({required this.start, required this.end});

  @UtcDateTimeConverter()
  final DateTime start;
  @UtcDateTimeConverter()
  final DateTime end;

  factory SleepTimesUpdate.fromJson(Map<String, dynamic> json) =>
      _$SleepTimesUpdateFromJson(json);

  Map<String, dynamic> toJson() => _$SleepTimesUpdateToJson(this);
}
