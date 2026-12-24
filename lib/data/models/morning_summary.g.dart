// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'morning_summary.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MorningSummaryPlan _$MorningSummaryPlanFromJson(Map<String, dynamic> json) =>
    MorningSummaryPlan(
      bed: json['bed'] as String?,
      wake: json['wake'] as String?,
      sleepNeedMin: (json['sleepNeedMin'] as num?)?.toInt(),
      targetMin: (json['targetMin'] as num?)?.toInt(),
    );

Map<String, dynamic> _$MorningSummaryPlanToJson(MorningSummaryPlan instance) =>
    <String, dynamic>{
      'bed': ?instance.bed,
      'wake': ?instance.wake,
      'sleepNeedMin': ?instance.sleepNeedMin,
      'targetMin': ?instance.targetMin,
    };

MorningSummaryActual _$MorningSummaryActualFromJson(
  Map<String, dynamic> json,
) => MorningSummaryActual(
  bed: json['bed'] as String?,
  wake: json['wake'] as String?,
  asleepMin: (json['asleepMin'] as num?)?.toInt(),
);

Map<String, dynamic> _$MorningSummaryActualToJson(
  MorningSummaryActual instance,
) => <String, dynamic>{
  'bed': ?instance.bed,
  'wake': ?instance.wake,
  'asleepMin': ?instance.asleepMin,
};

MorningSummaryDeltas _$MorningSummaryDeltasFromJson(
  Map<String, dynamic> json,
) => MorningSummaryDeltas(
  bedMin: (json['bedMin'] as num?)?.toInt(),
  wakeMin: (json['wakeMin'] as num?)?.toInt(),
);

Map<String, dynamic> _$MorningSummaryDeltasToJson(
  MorningSummaryDeltas instance,
) => <String, dynamic>{
  'bedMin': ?instance.bedMin,
  'wakeMin': ?instance.wakeMin,
};

MorningSummaryAlarm _$MorningSummaryAlarmFromJson(Map<String, dynamic> json) =>
    MorningSummaryAlarm(
      firedAt: _$JsonConverterFromJson<String, DateTime>(
        json['firedAt'],
        const UtcDateTimeConverter().fromJson,
      ),
      skipped: json['skipped'] as bool?,
      stoppedAt: _$JsonConverterFromJson<String, DateTime>(
        json['stoppedAt'],
        const UtcDateTimeConverter().fromJson,
      ),
      stopTaps: (json['stopTaps'] as num?)?.toInt(),
    );

Map<String, dynamic> _$MorningSummaryAlarmToJson(
  MorningSummaryAlarm instance,
) => <String, dynamic>{
  'firedAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.firedAt,
    const UtcDateTimeConverter().toJson,
  ),
  'skipped': ?instance.skipped,
  'stoppedAt': ?_$JsonConverterToJson<String, DateTime>(
    instance.stoppedAt,
    const UtcDateTimeConverter().toJson,
  ),
  'stopTaps': ?instance.stopTaps,
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

MorningSummary _$MorningSummaryFromJson(
  Map<String, dynamic> json,
) => MorningSummary(
  dayKey: json['dayKey'] as String,
  plan: json['plan'] == null
      ? null
      : MorningSummaryPlan.fromJson(json['plan'] as Map<String, dynamic>),
  actual: json['actual'] == null
      ? null
      : MorningSummaryActual.fromJson(json['actual'] as Map<String, dynamic>),
  deltas: json['deltas'] == null
      ? null
      : MorningSummaryDeltas.fromJson(json['deltas'] as Map<String, dynamic>),
  alarm: json['alarm'] == null
      ? null
      : MorningSummaryAlarm.fromJson(json['alarm'] as Map<String, dynamic>),
  streak: (json['streak'] as num?)?.toInt(),
);

Map<String, dynamic> _$MorningSummaryToJson(MorningSummary instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'plan': ?instance.plan?.toJson(),
      'actual': ?instance.actual?.toJson(),
      'deltas': ?instance.deltas?.toJson(),
      'alarm': ?instance.alarm?.toJson(),
      'streak': ?instance.streak,
    };
