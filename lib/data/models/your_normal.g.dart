// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'your_normal.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

YourNormalBaseline _$YourNormalBaselineFromJson(Map<String, dynamic> json) =>
    YourNormalBaseline(
      nights: (json['nights'] as num).toInt(),
      of: (json['of'] as num).toInt(),
    );

Map<String, dynamic> _$YourNormalBaselineToJson(YourNormalBaseline instance) =>
    <String, dynamic>{'nights': instance.nights, 'of': instance.of};

YourNormalSignal _$YourNormalSignalFromJson(Map<String, dynamic> json) =>
    YourNormalSignal(
      id: json['id'] as String,
      label: json['label'] as String?,
      today: (json['today'] as num?)?.toDouble(),
      low: (json['low'] as num?)?.toDouble(),
      high: (json['high'] as num?)?.toDouble(),
      previousLow: (json['previousLow'] as num?)?.toDouble(),
      previousHigh: (json['previousHigh'] as num?)?.toDouble(),
      nightsCounted: (json['nightsCounted'] as num?)?.toInt(),
      partialNights: (json['partialNights'] as num?)?.toInt(),
    );

Map<String, dynamic> _$YourNormalSignalToJson(YourNormalSignal instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'today': instance.today,
      'low': instance.low,
      'high': instance.high,
      'previousLow': instance.previousLow,
      'previousHigh': instance.previousHigh,
      'nightsCounted': instance.nightsCounted,
      'partialNights': instance.partialNights,
    };

YourNormal _$YourNormalFromJson(Map<String, dynamic> json) {
  $checkKeys(json, requiredKeys: const ['signals']);
  return YourNormal(
    dayKey: json['dayKey'] as String,
    baseline: YourNormalBaseline.fromJson(
      json['baseline'] as Map<String, dynamic>,
    ),
    signals:
        (json['signals'] as List<dynamic>?)
            ?.map((e) => YourNormalSignal.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

Map<String, dynamic> _$YourNormalToJson(YourNormal instance) =>
    <String, dynamic>{
      'dayKey': instance.dayKey,
      'baseline': instance.baseline.toJson(),
      'signals': instance.signals.map((e) => e.toJson()).toList(),
    };
