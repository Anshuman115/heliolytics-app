// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_upload_queue.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UploadQueueNight _$UploadQueueNightFromJson(Map<String, dynamic> json) =>
    UploadQueueNight(
      date: json['date'] as String,
      kinds: (json['kinds'] as List<dynamic>).map((e) => e as String).toList(),
      bytes: (json['bytes'] as num).toInt(),
    );

Map<String, dynamic> _$UploadQueueNightToJson(UploadQueueNight instance) =>
    <String, dynamic>{
      'date': instance.date,
      'kinds': instance.kinds,
      'bytes': instance.bytes,
    };

UploadQueueDay _$UploadQueueDayFromJson(Map<String, dynamic> json) =>
    UploadQueueDay(date: json['date'] as String, sent: json['sent'] as bool);

Map<String, dynamic> _$UploadQueueDayToJson(UploadQueueDay instance) =>
    <String, dynamic>{'date': instance.date, 'sent': instance.sent};

StrapUploadQueue _$StrapUploadQueueFromJson(Map<String, dynamic> json) =>
    StrapUploadQueue(
      nights: (json['nights'] as List<dynamic>)
          .map((e) => UploadQueueNight.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastNights: (json['lastNights'] as List<dynamic>)
          .map((e) => UploadQueueDay.fromJson(e as Map<String, dynamic>))
          .toList(),
      wifiOnly: json['wifiOnly'] as bool,
      uploadAfterSync: json['uploadAfterSync'] as bool,
      connection: $enumDecode(_$UploadConnectionEnumMap, json['connection']),
    );

Map<String, dynamic> _$StrapUploadQueueToJson(StrapUploadQueue instance) =>
    <String, dynamic>{
      'nights': instance.nights.map((e) => e.toJson()).toList(),
      'lastNights': instance.lastNights.map((e) => e.toJson()).toList(),
      'wifiOnly': instance.wifiOnly,
      'uploadAfterSync': instance.uploadAfterSync,
      'connection': _$UploadConnectionEnumMap[instance.connection]!,
    };

const _$UploadConnectionEnumMap = {
  UploadConnection.wifi: 'wifi',
  UploadConnection.mobile: 'mobile',
};
