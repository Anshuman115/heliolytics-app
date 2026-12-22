// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'on_your_feet_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OnYourFeetHour _$OnYourFeetHourFromJson(Map<String, dynamic> json) =>
    OnYourFeetHour(
      hour: (json['hour'] as num).toInt(),
      runMin: (json['runMin'] as num?)?.toInt() ?? 0,
      walkMin: (json['walkMin'] as num?)?.toInt() ?? 0,
      standMin: (json['standMin'] as num?)?.toInt() ?? 0,
      sitMin: (json['sitMin'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$OnYourFeetHourToJson(OnYourFeetHour instance) =>
    <String, dynamic>{
      'hour': instance.hour,
      'runMin': instance.runMin,
      'walkMin': instance.walkMin,
      'standMin': instance.standMin,
      'sitMin': instance.sitMin,
    };

OnYourFeetOffWrist _$OnYourFeetOffWristFromJson(Map<String, dynamic> json) =>
    OnYourFeetOffWrist(
      startedAt: const UtcDateTimeConverter().fromJson(
        json['startedAt'] as String,
      ),
      endedAt: const UtcDateTimeConverter().fromJson(json['endedAt'] as String),
    );

Map<String, dynamic> _$OnYourFeetOffWristToJson(OnYourFeetOffWrist instance) =>
    <String, dynamic>{
      'startedAt': const UtcDateTimeConverter().toJson(instance.startedAt),
      'endedAt': const UtcDateTimeConverter().toJson(instance.endedAt),
    };

OnYourFeetTotals _$OnYourFeetTotalsFromJson(Map<String, dynamic> json) =>
    OnYourFeetTotals(
      walkMin: (json['walkMin'] as num?)?.toInt(),
      standMin: (json['standMin'] as num?)?.toInt(),
      runMin: (json['runMin'] as num?)?.toInt(),
      sitMin: (json['sitMin'] as num?)?.toInt(),
      onFeetMin: (json['onFeetMin'] as num?)?.toInt(),
      longestSitMin: (json['longestSitMin'] as num?)?.toInt(),
      longestSitStartedAt: _$JsonConverterFromJson<String, DateTime>(
        json['longestSitStartedAt'],
        const UtcDateTimeConverter().fromJson,
      ),
      longSit: json['longSit'] as bool? ?? false,
    );

Map<String, dynamic> _$OnYourFeetTotalsToJson(OnYourFeetTotals instance) =>
    <String, dynamic>{
      'walkMin': instance.walkMin,
      'standMin': instance.standMin,
      'runMin': instance.runMin,
      'sitMin': instance.sitMin,
      'onFeetMin': instance.onFeetMin,
      'longestSitMin': instance.longestSitMin,
      'longestSitStartedAt': _$JsonConverterToJson<String, DateTime>(
        instance.longestSitStartedAt,
        const UtcDateTimeConverter().toJson,
      ),
      'longSit': instance.longSit,
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);

OnYourFeetCoverage _$OnYourFeetCoverageFromJson(Map<String, dynamic> json) =>
    OnYourFeetCoverage(
      recordedMin: (json['recordedMin'] as num?)?.toInt() ?? 0,
      offWristMin: (json['offWristMin'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$OnYourFeetCoverageToJson(OnYourFeetCoverage instance) =>
    <String, dynamic>{
      'recordedMin': instance.recordedMin,
      'offWristMin': instance.offWristMin,
    };

OnYourFeetDay _$OnYourFeetDayFromJson(
  Map<String, dynamic> json,
) => OnYourFeetDay(
  dayKey: json['dayKey'] as String,
  totals: json['totals'] == null
      ? null
      : OnYourFeetTotals.fromJson(json['totals'] as Map<String, dynamic>),
  coverage: json['coverage'] == null
      ? null
      : OnYourFeetCoverage.fromJson(json['coverage'] as Map<String, dynamic>),
  offWrist:
      (json['offWrist'] as List<dynamic>?)
          ?.map((e) => OnYourFeetOffWrist.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  hourly:
      (json['hourly'] as List<dynamic>?)
          ?.map((e) => OnYourFeetHour.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$OnYourFeetDayToJson(OnYourFeetDay instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'totals': ?instance.totals?.toJson(),
      'coverage': instance.coverage?.toJson(),
      'offWrist': instance.offWrist.map((e) => e.toJson()).toList(),
      'hourly': instance.hourly.map((e) => e.toJson()).toList(),
    };
