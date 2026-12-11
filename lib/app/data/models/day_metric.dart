import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/hrv_sdnn.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/recovery_baseline.dart';
import 'package:heliolytics/app/data/models/strap_readiness.dart';
import 'package:heliolytics/app/data/models/verdict.dart';

part 'day_metric.g.dart';

/// One day of consolidated C3 daily metrics. Missing measurements stay null.
@JsonSerializable()
class DayMetric {
  const DayMetric({
    required this.dayKey,
    this.steps,
    this.avgHr,
    this.restingHr,
    this.hrvRmssd,
    this.hrvSdnn,
    this.respRate,
    this.spo2Avg,
    this.spo2Samples = 0,
    this.stressAvg,
    this.skinTempNightC,
    this.skinTempDeviationC,
    this.sleepScore,
    this.sleepMins,
    this.sleepDeepMins,
    this.sleepRemMins,
    this.sleepLightMins,
    this.sleepWakeMins,
    this.timeInBedMins,
    this.sleepEfficiencyPct,
    this.sleepDebtMin,
    this.workoutCount = 0,
    this.autoActivityCount = 0,
    this.workoutCalories,
    this.dayCaloriesKcal,
    this.trainingLoad,
    this.paiScore,
    this.readiness,
    this.readinessBand,
    this.readinessComponents,
    this.verdict,
    this.recoveryBaseline,
    this.strapReadiness,
  });

  final String dayKey;
  final int? steps;
  final double? avgHr;
  final double? restingHr;
  final double? hrvRmssd;

  /// The served SDNN summary for this day. Null until the server serves it.
  @JsonKey(includeIfNull: false)
  final HrvSdnn? hrvSdnn;
  final double? respRate;
  final double? spo2Avg;
  @JsonKey(defaultValue: 0)
  final int spo2Samples;
  final double? stressAvg;
  final double? skinTempNightC;
  final double? skinTempDeviationC;
  final int? sleepScore;
  final int? sleepMins;
  final int? sleepDeepMins;
  final int? sleepRemMins;
  final int? sleepLightMins;
  final int? sleepWakeMins;
  final int? timeInBedMins;
  final int? sleepEfficiencyPct;

  /// The sleep debt for the coming night, in minutes. Null until the server
  /// sends `sleepDebtMin`.
  @JsonKey(includeIfNull: false)
  final int? sleepDebtMin;
  @JsonKey(defaultValue: 0)
  final int workoutCount;
  @JsonKey(defaultValue: 0)
  final int autoActivityCount;
  final int? workoutCalories;

  /// The whole day's calories, resting plus active. Never [workoutCalories];
  /// null until the server's energy model computes it.
  final int? dayCaloriesKcal;
  final double? trainingLoad;
  final int? paiScore;
  final int? readiness;
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final ReadinessBand? readinessBand;
  final ReadinessComponents? readinessComponents;
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final Verdict? verdict;
  final RecoveryBaseline? recoveryBaseline;
  final StrapReadiness? strapReadiness;

  bool get hasMeasuredSpo2 => spo2Samples > 0 && spo2Avg != null;

  factory DayMetric.fromJson(Map<String, dynamic> json) =>
      _$DayMetricFromJson(json);

  Map<String, dynamic> toJson() => _$DayMetricToJson(this);
}
