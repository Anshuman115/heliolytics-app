// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup_zip.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackupZip _$BackupZipFromJson(Map<String, dynamic> json) => BackupZip(
  zipBase64: json['zipBase64'] as String,
  fileName: json['fileName'] as String?,
  dayKey: json['dayKey'] as String?,
  sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
);

Map<String, dynamic> _$BackupZipToJson(BackupZip instance) => <String, dynamic>{
  'zipBase64': instance.zipBase64,
  'fileName': ?instance.fileName,
  'dayKey': ?instance.dayKey,
  'sizeBytes': ?instance.sizeBytes,
};
