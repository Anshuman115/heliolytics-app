// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_release.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppRelease _$AppReleaseFromJson(Map<String, dynamic> json) => AppRelease(
  version: json['version'] as String,
  notes:
      (json['notes'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  publishedAt: json['publishedAt'] == null
      ? null
      : DateTime.parse(json['publishedAt'] as String),
  pageUrl: json['pageUrl'] as String?,
  apkUrl: json['apkUrl'] as String?,
  sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
  sha256: json['sha256'] as String?,
);

Map<String, dynamic> _$AppReleaseToJson(AppRelease instance) =>
    <String, dynamic>{
      'version': instance.version,
      'notes': instance.notes,
      'publishedAt': ?instance.publishedAt?.toIso8601String(),
      'pageUrl': ?instance.pageUrl,
      'apkUrl': ?instance.apkUrl,
      'sizeBytes': ?instance.sizeBytes,
      'sha256': ?instance.sha256,
    };
