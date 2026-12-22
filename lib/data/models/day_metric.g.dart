// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'day_metric.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DayMetric _$DayMetricFromJson(Map<String, dynamic> json) => DayMetric(
  dayKey: json['dayKey'] as String,
  steps: (json['steps'] as num?)?.toInt(),
  avgHr: (json['avgHr'] as num?)?.toDouble(),
  restingHr: (json['restingHr'] as num?)?.toDouble(),
  hrvRmssd: (json['hrvRmssd'] as num?)?.toDouble(),
  hrvSdnn: json['hrvSdnn'] == null
      ? null
      : HrvSdnn.fromJson(json['hrvSdnn'] as Map<String, dynamic>),
  respRate: (json['respRate'] as num?)?.toDouble(),
  spo2Avg: (json['spo2Avg'] as num?)?.toDouble(),
  spo2Samples: (json['spo2Samples'] as num?)?.toInt() ?? 0,
  stressAvg: (json['stressAvg'] as num?)?.toDouble(),
  skinTempNightC: (json['skinTempNightC'] as num?)?.toDouble(),
  skinTempDeviationC: (json['skinTempDeviationC'] as num?)?.toDouble(),
  sleepScore: (json['sleepScore'] as num?)?.toInt(),
  sleepMins: (json['sleepMins'] as num?)?.toInt(),
  sleepDeepMins: (json['sleepDeepMins'] as num?)?.toInt(),
  sleepRemMins: (json['sleepRemMins'] as num?)?.toInt(),
  sleepLightMins: (json['sleepLightMins'] as num?)?.toInt(),
  sleepWakeMins: (json['sleepWakeMins'] as num?)?.toInt(),
  timeInBedMins: (json['timeInBedMins'] as num?)?.toInt(),
  sleepEfficiencyPct: (json['sleepEfficiencyPct'] as num?)?.toInt(),
  sleepDebtMin: (json['sleepDebtMin'] as num?)?.toInt(),
  workoutCount: (json['workoutCount'] as num?)?.toInt() ?? 0,
  autoActivityCount: (json['autoActivityCount'] as num?)?.toInt() ?? 0,
  workoutCalories: (json['workoutCalories'] as num?)?.toInt(),
  dayCaloriesKcal: (json['dayCaloriesKcal'] as num?)?.toInt(),
  trainingLoad: (json['trainingLoad'] as num?)?.toDouble(),
  paiScore: (json['paiScore'] as num?)?.toInt(),
  readiness: (json['readiness'] as num?)?.toInt(),
  readinessBand: $enumDecodeNullable(
    _$ReadinessBandEnumMap,
    json['readinessBand'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  readinessComponents: json['readinessComponents'] == null
      ? null
      : ReadinessComponents.fromJson(
          json['readinessComponents'] as Map<String, dynamic>,
        ),
  verdict: $enumDecodeNullable(
    _$VerdictEnumMap,
    json['verdict'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  recoveryBaseline: json['recoveryBaseline'] == null
      ? null
      : RecoveryBaseline.fromJson(
          json['recoveryBaseline'] as Map<String, dynamic>,
        ),
  strapReadiness: json['strapReadiness'] == null
      ? null
      : StrapReadiness.fromJson(json['strapReadiness'] as Map<String, dynamic>),
);

Map<String, dynamic> _$DayMetricToJson(DayMetric instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'steps': instance.steps,
  'avgHr': instance.avgHr,
  'restingHr': instance.restingHr,
  'hrvRmssd': instance.hrvRmssd,
  'hrvSdnn': ?instance.hrvSdnn?.toJson(),
  'respRate': instance.respRate,
  'spo2Avg': instance.spo2Avg,
  'spo2Samples': instance.spo2Samples,
  'stressAvg': instance.stressAvg,
  'skinTempNightC': instance.skinTempNightC,
  'skinTempDeviationC': instance.skinTempDeviationC,
  'sleepScore': instance.sleepScore,
  'sleepMins': instance.sleepMins,
  'sleepDeepMins': instance.sleepDeepMins,
  'sleepRemMins': instance.sleepRemMins,
  'sleepLightMins': instance.sleepLightMins,
  'sleepWakeMins': instance.sleepWakeMins,
  'timeInBedMins': instance.timeInBedMins,
  'sleepEfficiencyPct': instance.sleepEfficiencyPct,
  'sleepDebtMin': ?instance.sleepDebtMin,
  'workoutCount': instance.workoutCount,
  'autoActivityCount': instance.autoActivityCount,
  'workoutCalories': instance.workoutCalories,
  'dayCaloriesKcal': instance.dayCaloriesKcal,
  'trainingLoad': instance.trainingLoad,
  'paiScore': instance.paiScore,
  'readiness': instance.readiness,
  'readinessBand': _$ReadinessBandEnumMap[instance.readinessBand],
  'readinessComponents': instance.readinessComponents?.toJson(),
  'verdict': _$VerdictEnumMap[instance.verdict],
  'recoveryBaseline': instance.recoveryBaseline?.toJson(),
  'strapReadiness': instance.strapReadiness?.toJson(),
};

const _$ReadinessBandEnumMap = {
  ReadinessBand.good: 'good',
  ReadinessBand.fair: 'fair',
  ReadinessBand.low: 'low',
};

const _$VerdictEnumMap = {
  Verdict.push: 'Push',
  Verdict.train: 'Train',
  Verdict.easy: 'Easy',
  Verdict.rest: 'Rest',
};
