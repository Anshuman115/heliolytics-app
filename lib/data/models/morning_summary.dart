import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/json_converters.dart';

part 'morning_summary.g.dart';

/// The plan side of one night: the local clock times the plan asked for and
/// the sleep need it was based on.
@JsonSerializable()
class MorningSummaryPlan {
  const MorningSummaryPlan({
    this.bed,
    this.wake,
    this.sleepNeedMin,
    this.targetMin,
  });

  /// The planned lights-out time, local `HH:MM`.
  @JsonKey(includeIfNull: false)
  final String? bed;

  /// The planned wake time, local `HH:MM`.
  @JsonKey(includeIfNull: false)
  final String? wake;

  /// The sleep need the plan asked for.
  @JsonKey(includeIfNull: false)
  final int? sleepNeedMin;

  /// The minutes [bed] counts back from [wake]: the sleep goal once one is
  /// set, else the need. Null from a server that does not send it.
  @JsonKey(includeIfNull: false)
  final int? targetMin;

  /// The sleep the night is held against.
  int? get askedMin => targetMin ?? sleepNeedMin;

  factory MorningSummaryPlan.fromJson(Map<String, dynamic> json) =>
      _$MorningSummaryPlanFromJson(json);

  Map<String, dynamic> toJson() => _$MorningSummaryPlanToJson(this);
}

/// The night itself: what actually happened.
@JsonSerializable()
class MorningSummaryActual {
  const MorningSummaryActual({this.bed, this.wake, this.asleepMin});

  /// The local clock time sleep began, `HH:MM`.
  @JsonKey(includeIfNull: false)
  final String? bed;

  /// The local clock time the user got up, `HH:MM`.
  @JsonKey(includeIfNull: false)
  final String? wake;

  /// Minutes asleep during the night.
  @JsonKey(includeIfNull: false)
  final int? asleepMin;

  factory MorningSummaryActual.fromJson(Map<String, dynamic> json) =>
      _$MorningSummaryActualFromJson(json);

  Map<String, dynamic> toJson() => _$MorningSummaryActualToJson(this);
}

/// How far the night ran from the plan. Positive means later, negative means
/// earlier.
@JsonSerializable()
class MorningSummaryDeltas {
  const MorningSummaryDeltas({this.bedMin, this.wakeMin});

  @JsonKey(includeIfNull: false)
  final int? bedMin;
  @JsonKey(includeIfNull: false)
  final int? wakeMin;

  factory MorningSummaryDeltas.fromJson(Map<String, dynamic> json) =>
      _$MorningSummaryDeltasFromJson(json);

  Map<String, dynamic> toJson() => _$MorningSummaryDeltasToJson(this);
}

/// What the strap alarm did that morning.
@JsonSerializable()
class MorningSummaryAlarm {
  const MorningSummaryAlarm({
    this.firedAt,
    this.skipped,
    this.stoppedAt,
    this.stopTaps,
  });

  /// When the alarm fired; null when it never fired.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? firedAt;

  /// True when the alarm was skipped, for example because the strap saw the
  /// user was already up.
  @JsonKey(includeIfNull: false)
  final bool? skipped;

  /// When the alarm was stopped; null when it was not stopped.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? stoppedAt;

  /// How many taps on the strap stopped the alarm; null when it was not
  /// stopped by taps.
  @JsonKey(includeIfNull: false)
  final int? stopTaps;

  factory MorningSummaryAlarm.fromJson(Map<String, dynamic> json) =>
      _$MorningSummaryAlarmFromJson(json);

  Map<String, dynamic> toJson() => _$MorningSummaryAlarmToJson(this);
}

/// `GET /api/morning-summary?date=YYYY-MM-DD`: one night drawn against its
/// plan, with the deltas the sleep page's Morning row shows.
@JsonSerializable()
class MorningSummary {
  const MorningSummary({
    required this.dayKey,
    this.plan,
    this.actual,
    this.deltas,
    this.alarm,
    this.streak,
  });

  /// The night the summary describes, an Asia/Kolkata day.
  final String dayKey;

  @JsonKey(includeIfNull: false)
  final MorningSummaryPlan? plan;
  @JsonKey(includeIfNull: false)
  final MorningSummaryActual? actual;
  @JsonKey(includeIfNull: false)
  final MorningSummaryDeltas? deltas;
  @JsonKey(includeIfNull: false)
  final MorningSummaryAlarm? alarm;

  /// The run of nights that hit the plan, this night included.
  @JsonKey(includeIfNull: false)
  final int? streak;

  /// Minutes asleep minus what the plan asked for; null without both values.
  int? get asleepDeltaMin {
    final asleep = actual?.asleepMin;
    final asked = plan?.askedMin;
    if (asleep == null || asked == null) return null;
    return asleep - asked;
  }

  factory MorningSummary.fromJson(Map<String, dynamic> json) =>
      _$MorningSummaryFromJson(json);

  Map<String, dynamic> toJson() => _$MorningSummaryToJson(this);
}
