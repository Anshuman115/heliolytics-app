import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'nudges.g.dart';

/// What a nudge points at: the day it belongs to and the metric it came from.
@JsonSerializable()
class NudgeLink {
  const NudgeLink({this.dayKey, this.metric});

  /// The Asia/Kolkata day the nudge belongs to.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// The metric the nudge came from, for example `hr` or `spo2`.
  @JsonKey(includeIfNull: false)
  final String? metric;

  factory NudgeLink.fromJson(Map<String, dynamic> json) =>
      _$NudgeLinkFromJson(json);

  Map<String, dynamic> toJson() => _$NudgeLinkToJson(this);
}

/// One nudge from `GET /api/nudges`.
///
/// [type] is the wire kind: `highHeartRate`, `spo2Dip`, `highStress`,
/// `irregularRhythm`, `bodyCheck`, `restingHr`, `lowBattery`, `strapOff`,
/// `staleSync` or `checkInReminder`. Value and unit are absent on the kinds
/// that carry no number.
@JsonSerializable()
class Nudge {
  const Nudge({
    required this.id,
    required this.type,
    required this.at,
    this.value,
    this.unit,
    this.atRest,
    this.read = false,
    this.clientId,
    this.link,
    this.remindAt,
  });

  final String id;
  final String type;

  /// The local instant the nudge was raised at.
  @UtcDateTimeConverter()
  final DateTime at;

  /// The reading behind a health nudge; null for the kinds with no number.
  @JsonKey(includeIfNull: false)
  final int? value;

  /// The unit of [value], for example `bpm` or `%`; null when there is none.
  @JsonKey(includeIfNull: false)
  final String? unit;

  /// True when the nudge was raised at rest. Absent until the server sends it.
  @JsonKey(includeIfNull: false)
  final bool? atRest;

  @JsonKey(defaultValue: false)
  final bool read;

  /// Set only on a nudge the phone sent.
  final String? clientId;

  @JsonKey(includeIfNull: false)
  final NudgeLink? link;

  /// The time the user asked to be reminded again; null when none is set.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? remindAt;

  factory Nudge.fromJson(Map<String, dynamic> json) => _$NudgeFromJson(json);

  Map<String, dynamic> toJson() => _$NudgeToJson(this);
}

/// How many nudges the server holds per filter.
@JsonSerializable()
class NudgeCounts {
  const NudgeCounts({this.all = 0, this.health = 0, this.system = 0});

  @JsonKey(defaultValue: 0)
  final int all;

  @JsonKey(defaultValue: 0)
  final int health;

  @JsonKey(defaultValue: 0)
  final int system;

  factory NudgeCounts.fromJson(Map<String, dynamic> json) =>
      _$NudgeCountsFromJson(json);

  Map<String, dynamic> toJson() => _$NudgeCountsToJson(this);
}

/// The reply of `GET /api/nudges?filter=...`: the unread count, the per-filter
/// counts and the nudges themselves, newest first.
@JsonSerializable()
class Nudges {
  const Nudges({
    this.unread = 0,
    this.counts = const NudgeCounts(),
    this.items = const [],
  });

  @JsonKey(defaultValue: 0)
  final int unread;

  final NudgeCounts counts;

  @JsonKey(defaultValue: <Nudge>[])
  final List<Nudge> items;

  factory Nudges.fromJson(Map<String, dynamic> json) => _$NudgesFromJson(json);

  Map<String, dynamic> toJson() => _$NudgesToJson(this);
}
