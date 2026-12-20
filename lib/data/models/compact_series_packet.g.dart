// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'compact_series_packet.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CompactSeriesPacket _$CompactSeriesPacketFromJson(Map<String, dynamic> json) =>
    CompactSeriesPacket(
      dayKey: json['dayKey'] as String,
      startTime: const UtcDateTimeConverter().fromJson(
        json['startTime'] as String,
      ),
      offsets: (json['offsets'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      values: (json['values'] as List<dynamic>).map((e) => e as num).toList(),
      metric: json['metric'] as String?,
    );

Map<String, dynamic> _$CompactSeriesPacketToJson(
  CompactSeriesPacket instance,
) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'startTime': const UtcDateTimeConverter().toJson(instance.startTime),
  'offsets': instance.offsets,
  'values': instance.values,
  'metric': instance.metric,
};
