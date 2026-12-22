// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_score.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SleepScoreFactor _$SleepScoreFactorFromJson(Map<String, dynamic> json) =>
    SleepScoreFactor(
      key: json['key'] as String,
      label: json['label'] as String?,
      value: (json['value'] as num?)?.toInt(),
      unit: json['unit'] as String?,
      need: (json['need'] as num?)?.toInt(),
      rating: $enumDecodeNullable(
        _$SleepFactorRatingEnumMap,
        json['rating'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$SleepScoreFactorToJson(SleepScoreFactor instance) =>
    <String, dynamic>{
      'key': instance.key,
      'label': ?instance.label,
      'value': ?instance.value,
      'unit': ?instance.unit,
      'need': ?instance.need,
      'rating': ?_$SleepFactorRatingEnumMap[instance.rating],
    };

const _$SleepFactorRatingEnumMap = {
  SleepFactorRating.helping: 'helping',
  SleepFactorRating.onTrack: 'onTrack',
  SleepFactorRating.holdingBackALittle: 'holdingBackALittle',
  SleepFactorRating.holdingBack: 'holdingBack',
};

SleepScoreAwakeThresholds _$SleepScoreAwakeThresholdsFromJson(
  Map<String, dynamic> json,
) => SleepScoreAwakeThresholds(
  helpingMaxMin: (json['helpingMaxMin'] as num?)?.toInt(),
  onTrackMaxMin: (json['onTrackMaxMin'] as num?)?.toInt(),
  holdingBackMaxMin: (json['holdingBackMaxMin'] as num?)?.toInt(),
);

Map<String, dynamic> _$SleepScoreAwakeThresholdsToJson(
  SleepScoreAwakeThresholds instance,
) => <String, dynamic>{
  'helpingMaxMin': ?instance.helpingMaxMin,
  'onTrackMaxMin': ?instance.onTrackMaxMin,
  'holdingBackMaxMin': ?instance.holdingBackMaxMin,
};

SleepScoreThresholds _$SleepScoreThresholdsFromJson(
  Map<String, dynamic> json,
) => SleepScoreThresholds(
  onTrackPct: (json['onTrackPct'] as num?)?.toInt(),
  holdingBackPct: (json['holdingBackPct'] as num?)?.toInt(),
  awake: json['awake'] == null
      ? null
      : SleepScoreAwakeThresholds.fromJson(
          json['awake'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$SleepScoreThresholdsToJson(
  SleepScoreThresholds instance,
) => <String, dynamic>{
  'onTrackPct': ?instance.onTrackPct,
  'holdingBackPct': ?instance.holdingBackPct,
  'awake': ?instance.awake?.toJson(),
};

SleepScore _$SleepScoreFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['factors'],
    disallowNullValues: const ['factors'],
  );
  return SleepScore(
    dayKey: json['dayKey'] as String,
    score: (json['score'] as num?)?.toInt(),
    factors: (json['factors'] as List<dynamic>)
        .map((e) => SleepScoreFactor.fromJson(e as Map<String, dynamic>))
        .toList(),
    band: $enumDecodeNullable(
      _$ReadinessBandEnumMap,
      json['band'],
      unknownValue: JsonKey.nullForUndefinedEnumValue,
    ),
    thresholds: json['thresholds'] == null
        ? null
        : SleepScoreThresholds.fromJson(
            json['thresholds'] as Map<String, dynamic>,
          ),
  );
}

Map<String, dynamic> _$SleepScoreToJson(SleepScore instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'score': instance.score,
      'band': ?_$ReadinessBandEnumMap[instance.band],
      'factors': instance.factors.map((e) => e.toJson()).toList(),
      'thresholds': ?instance.thresholds?.toJson(),
    };

const _$ReadinessBandEnumMap = {
  ReadinessBand.good: 'good',
  ReadinessBand.fair: 'fair',
  ReadinessBand.low: 'low',
};
