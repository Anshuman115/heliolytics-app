// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_hr_alerts.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapHrAlerts _$StrapHrAlertsFromJson(Map<String, dynamic> json) =>
    StrapHrAlerts(
      bandMinBpm: (json['bandMinBpm'] as num).toInt(),
      bandMaxBpm: (json['bandMaxBpm'] as num).toInt(),
      lowBpm: (json['lowBpm'] as num).toInt(),
      highBpm: (json['highBpm'] as num).toInt(),
      measuringInterval: $enumDecode(
        _$HrMeasuringIntervalEnumMap,
        json['measuringInterval'],
      ),
    );

Map<String, dynamic> _$StrapHrAlertsToJson(StrapHrAlerts instance) =>
    <String, dynamic>{
      'bandMinBpm': instance.bandMinBpm,
      'bandMaxBpm': instance.bandMaxBpm,
      'lowBpm': instance.lowBpm,
      'highBpm': instance.highBpm,
      'measuringInterval':
          _$HrMeasuringIntervalEnumMap[instance.measuringInterval]!,
    };

const _$HrMeasuringIntervalEnumMap = {
  HrMeasuringInterval.continuous: 'continuous',
  HrMeasuringInterval.every1Min: 'every1Min',
  HrMeasuringInterval.every5Min: 'every5Min',
  HrMeasuringInterval.every10Min: 'every10Min',
  HrMeasuringInterval.every30Min: 'every30Min',
};
