import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/readiness_components.dart';

part 'sleep_score.g.dart';

/// The rating the server gives one factor of a night's score.
enum SleepFactorRating {
  @JsonValue('helping')
  helping,
  @JsonValue('onTrack')
  onTrack,
  @JsonValue('holdingBackALittle')
  holdingBackALittle,
  @JsonValue('holdingBack')
  holdingBack,
}

/// One factor the server counted into a night's score.
@JsonSerializable()
class SleepScoreFactor {
  const SleepScoreFactor({
    required this.key,
    this.label,
    this.value,
    this.unit,
    this.need,
    this.rating,
  });

  /// `asleep` for time asleep, `awakeAfterOnset` for staying asleep.
  final String key;
  @JsonKey(includeIfNull: false)
  final String? label;

  /// The night's value in [unit].
  @JsonKey(includeIfNull: false)
  final int? value;

  /// `min` for both factors.
  @JsonKey(includeIfNull: false)
  final String? unit;

  /// The target the value is measured against, when the factor has one.
  @JsonKey(includeIfNull: false)
  final int? need;

  /// Null when the server sends no rating for the factor.
  @JsonKey(
    includeIfNull: false,
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final SleepFactorRating? rating;

  factory SleepScoreFactor.fromJson(Map<String, dynamic> json) =>
      _$SleepScoreFactorFromJson(json);

  Map<String, dynamic> toJson() => _$SleepScoreFactorToJson(this);
}

/// The awake-after-onset minute bounds the Staying asleep scale draws.
///
/// Under [helpingMaxMin] is helping, up to [onTrackMaxMin] is on track, up to
/// [holdingBackMaxMin] is holding back a little, and above it is holding back.
@JsonSerializable()
class SleepScoreAwakeThresholds {
  const SleepScoreAwakeThresholds({
    this.helpingMaxMin,
    this.onTrackMaxMin,
    this.holdingBackMaxMin,
  });

  @JsonKey(includeIfNull: false)
  final int? helpingMaxMin;
  @JsonKey(includeIfNull: false)
  final int? onTrackMaxMin;
  @JsonKey(includeIfNull: false)
  final int? holdingBackMaxMin;

  factory SleepScoreAwakeThresholds.fromJson(Map<String, dynamic> json) =>
      _$SleepScoreAwakeThresholdsFromJson(json);

  Map<String, dynamic> toJson() => _$SleepScoreAwakeThresholdsToJson(this);
}

/// The bounds behind a factor's rating. The server rates each factor itself;
/// the app only draws the bounds the detail scale shows.
@JsonSerializable()
class SleepScoreThresholds {
  const SleepScoreThresholds({
    this.onTrackPct,
    this.holdingBackPct,
    this.awake,
  });

  /// Time asleep as a share of the need: at or above it is on track.
  @JsonKey(includeIfNull: false)
  final int? onTrackPct;
  @JsonKey(includeIfNull: false)
  final int? holdingBackPct;
  @JsonKey(includeIfNull: false)
  final SleepScoreAwakeThresholds? awake;

  factory SleepScoreThresholds.fromJson(Map<String, dynamic> json) =>
      _$SleepScoreThresholdsFromJson(json);

  Map<String, dynamic> toJson() => _$SleepScoreThresholdsToJson(this);
}

/// `GET /api/sleep/{date}/score`: the factors that shaped one night's score,
/// with the rating the server gave each and the bounds behind those ratings.
///
/// A null [score] means the device sent none for the night.
@JsonSerializable()
class SleepScore {
  const SleepScore({
    required this.dayKey,
    required this.score,
    required this.factors,
    this.band,
    this.thresholds,
  });

  final String dayKey;

  /// Null when the device sent no score.
  final int? score;

  /// The label band beside the score, good, fair or low. Null when the
  /// server sends none.
  @JsonKey(
    includeIfNull: false,
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final ReadinessBand? band;

  @JsonKey(required: true, disallowNullValue: true)
  final List<SleepScoreFactor> factors;

  @JsonKey(includeIfNull: false)
  final SleepScoreThresholds? thresholds;

  /// True when the night has a score to draw.
  bool get hasScore => score != null;

  /// The factor with [key], or null when the server did not send it.
  SleepScoreFactor? factor(String key) {
    for (final entry in factors) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  factory SleepScore.fromJson(Map<String, dynamic> json) =>
      _$SleepScoreFromJson(json);

  Map<String, dynamic> toJson() => _$SleepScoreToJson(this);
}
