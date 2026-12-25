// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vo2_max_day.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Vo2MaxBand _$Vo2MaxBandFromJson(Map<String, dynamic> json) => Vo2MaxBand(
  label: json['label'] as String?,
  low: (json['low'] as num?)?.toDouble(),
  high: (json['high'] as num?)?.toDouble(),
);

Map<String, dynamic> _$Vo2MaxBandToJson(Vo2MaxBand instance) =>
    <String, dynamic>{
      'label': instance.label,
      'low': instance.low,
      'high': instance.high,
    };

Vo2MaxScale _$Vo2MaxScaleFromJson(Map<String, dynamic> json) => Vo2MaxScale(
  caption: json['caption'] as String?,
  bands:
      (json['bands'] as List<dynamic>?)
          ?.map((e) => Vo2MaxBand.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$Vo2MaxScaleToJson(Vo2MaxScale instance) =>
    <String, dynamic>{
      'caption': instance.caption,
      'bands': instance.bands.map((e) => e.toJson()).toList(),
    };

Vo2MaxFitnessAge _$Vo2MaxFitnessAgeFromJson(Map<String, dynamic> json) =>
    Vo2MaxFitnessAge(
      low: (json['low'] as num).toInt(),
      high: (json['high'] as num).toInt(),
    );

Map<String, dynamic> _$Vo2MaxFitnessAgeToJson(Vo2MaxFitnessAge instance) =>
    <String, dynamic>{'low': instance.low, 'high': instance.high};

Vo2MaxWithheld _$Vo2MaxWithheldFromJson(Map<String, dynamic> json) =>
    Vo2MaxWithheld(
      reason: $enumDecode(
        _$Vo2MaxWithheldReasonEnumMap,
        json['reason'],
        unknownValue: Vo2MaxWithheldReason.unknown,
      ),
      have: (json['have'] as num?)?.toInt(),
      need: (json['need'] as num?)?.toInt(),
    );

Map<String, dynamic> _$Vo2MaxWithheldToJson(Vo2MaxWithheld instance) =>
    <String, dynamic>{
      'reason': _$Vo2MaxWithheldReasonEnumMap[instance.reason]!,
      'have': instance.have,
      'need': instance.need,
    };

const _$Vo2MaxWithheldReasonEnumMap = {
  Vo2MaxWithheldReason.needsBirthDate: 'needs_birth_date',
  Vo2MaxWithheldReason.ageOutOfRange: 'age_out_of_range',
  Vo2MaxWithheldReason.needsSex: 'needs_sex',
  Vo2MaxWithheldReason.needsBody: 'needs_body',
  Vo2MaxWithheldReason.confirmBody: 'confirm_body',
  Vo2MaxWithheldReason.needsActivity: 'needs_activity',
  Vo2MaxWithheldReason.confirmActivity: 'confirm_activity',
  Vo2MaxWithheldReason.notApplicable: 'not_applicable',
  Vo2MaxWithheldReason.preparing: 'preparing',
  Vo2MaxWithheldReason.notEnoughNights: 'not_enough_nights',
  Vo2MaxWithheldReason.unknown: 'unknown',
};

Vo2MaxProfile _$Vo2MaxProfileFromJson(Map<String, dynamic> json) =>
    Vo2MaxProfile(
      asOf: json['asOf'] as String?,
      value: (json['value'] as num?)?.toDouble(),
      low: (json['low'] as num?)?.toDouble(),
      high: (json['high'] as num?)?.toDouble(),
      band: json['band'] == null
          ? null
          : Vo2MaxBand.fromJson(json['band'] as Map<String, dynamic>),
      fitnessAge: json['fitnessAge'] == null
          ? null
          : Vo2MaxFitnessAge.fromJson(
              json['fitnessAge'] as Map<String, dynamic>,
            ),
      restingHrBpm: (json['restingHrBpm'] as num?)?.toDouble(),
      nights: json['nights'] == null
          ? null
          : Coverage.fromJson(json['nights'] as Map<String, dynamic>),
      withheld: json['withheld'] == null
          ? null
          : Vo2MaxWithheld.fromJson(json['withheld'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$Vo2MaxProfileToJson(Vo2MaxProfile instance) =>
    <String, dynamic>{
      'asOf': instance.asOf,
      'value': instance.value,
      'low': instance.low,
      'high': instance.high,
      'band': instance.band?.toJson(),
      'fitnessAge': instance.fitnessAge?.toJson(),
      'restingHrBpm': instance.restingHrBpm,
      'nights': instance.nights?.toJson(),
      'withheld': instance.withheld?.toJson(),
    };

Vo2MaxSource _$Vo2MaxSourceFromJson(Map<String, dynamic> json) => Vo2MaxSource(
  activityId: json['activityId'] as String,
  dayKey: json['dayKey'] as String,
  value: (json['value'] as num).toDouble(),
  sportName: json['sportName'] as String?,
);

Map<String, dynamic> _$Vo2MaxSourceToJson(Vo2MaxSource instance) =>
    <String, dynamic>{
      'activityId': instance.activityId,
      'dayKey': instance.dayKey,
      'value': instance.value,
      'sportName': instance.sportName,
    };

Vo2MaxDayTotal _$Vo2MaxDayTotalFromJson(Map<String, dynamic> json) =>
    Vo2MaxDayTotal(
      dayKey: json['dayKey'] as String,
      value: (json['value'] as num?)?.toDouble(),
      classification: $enumDecodeNullable(
        _$Vo2MaxDayWeightEnumMap,
        json['classification'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
    );

Map<String, dynamic> _$Vo2MaxDayTotalToJson(Vo2MaxDayTotal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'value': instance.value,
      'classification': _$Vo2MaxDayWeightEnumMap[instance.classification],
    };

const _$Vo2MaxDayWeightEnumMap = {
  Vo2MaxDayWeight.newEstimate: 'new',
  Vo2MaxDayWeight.carried: 'carried',
};

Vo2MaxDay _$Vo2MaxDayFromJson(Map<String, dynamic> json) => Vo2MaxDay(
  dayKey: json['dayKey'] as String,
  unit: json['unit'] as String?,
  source: $enumDecodeNullable(_$Vo2MaxOriginEnumMap, json['source']),
  value: (json['value'] as num?)?.toDouble(),
  low: (json['low'] as num?)?.toDouble(),
  high: (json['high'] as num?)?.toDouble(),
  valueDay: json['valueDay'] as String?,
  activityId: json['activityId'] as String?,
  band: json['band'] == null
      ? null
      : Vo2MaxBand.fromJson(json['band'] as Map<String, dynamic>),
  scale: json['scale'] == null
      ? null
      : Vo2MaxScale.fromJson(json['scale'] as Map<String, dynamic>),
  profile: json['profile'] == null
      ? null
      : Vo2MaxProfile.fromJson(json['profile'] as Map<String, dynamic>),
  sources:
      (json['sources'] as List<dynamic>?)
          ?.map((e) => Vo2MaxSource.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  totals30:
      (json['totals30'] as List<dynamic>?)
          ?.map((e) => Vo2MaxDayTotal.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$Vo2MaxDayToJson(Vo2MaxDay instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'unit': instance.unit,
  'source': _$Vo2MaxOriginEnumMap[instance.source],
  'value': instance.value,
  'low': instance.low,
  'high': instance.high,
  'valueDay': instance.valueDay,
  'activityId': instance.activityId,
  'band': instance.band?.toJson(),
  'scale': instance.scale?.toJson(),
  'profile': instance.profile?.toJson(),
  'sources': instance.sources.map((e) => e.toJson()).toList(),
  'totals30': instance.totals30.map((e) => e.toJson()).toList(),
};

const _$Vo2MaxOriginEnumMap = {
  Vo2MaxOrigin.strapWorkout: 'strap_workout',
  Vo2MaxOrigin.strapLastValid: 'strap_last_valid',
  Vo2MaxOrigin.profile: 'profile',
};
