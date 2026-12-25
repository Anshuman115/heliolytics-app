// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_readiness.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapReadiness _$StrapReadinessFromJson(Map<String, dynamic> json) =>
    StrapReadiness(
      dayKey: json['dayKey'] as String,
      score: (json['score'] as num).toInt(),
      sleepHrvMs: (json['sleepHrvMs'] as num?)?.toInt(),
      sleepRhrBpm: (json['sleepRhrBpm'] as num?)?.toInt(),
      components: json['components'] == null
          ? null
          : StrapReadinessComponents.fromJson(
              json['components'] as Map<String, dynamic>,
            ),
      holdingBack:
          (json['holdingBack'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );

Map<String, dynamic> _$StrapReadinessToJson(StrapReadiness instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'score': instance.score,
      'sleepHrvMs': instance.sleepHrvMs,
      'sleepRhrBpm': instance.sleepRhrBpm,
      'components': instance.components?.toJson(),
      'holdingBack': instance.holdingBack,
    };

StrapReadinessComponents _$StrapReadinessComponentsFromJson(
  Map<String, dynamic> json,
) => StrapReadinessComponents(
  hrv: (json['hrv'] as num?)?.toInt(),
  skinTemp: (json['skinTemp'] as num?)?.toInt(),
  restingHr: (json['restingHr'] as num?)?.toInt(),
  breathing: (json['breathing'] as num?)?.toInt(),
);

Map<String, dynamic> _$StrapReadinessComponentsToJson(
  StrapReadinessComponents instance,
) => <String, dynamic>{
  'hrv': instance.hrv,
  'skinTemp': instance.skinTemp,
  'restingHr': instance.restingHr,
  'breathing': instance.breathing,
};
