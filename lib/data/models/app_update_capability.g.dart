// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_update_capability.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppUpdateCapability _$AppUpdateCapabilityFromJson(Map<String, dynamic> json) =>
    AppUpdateCapability(
      downloadedBytes: (json['downloadedBytes'] as num?)?.toInt() ?? 0,
      checksumMatches: json['checksumMatches'] as bool? ?? false,
      signatureMatches: json['signatureMatches'] as bool? ?? false,
      installAllowed: json['installAllowed'] as bool? ?? false,
      installed: json['installed'] as bool? ?? false,
      error: json['error'] as String?,
    );

Map<String, dynamic> _$AppUpdateCapabilityToJson(
  AppUpdateCapability instance,
) => <String, dynamic>{
  'downloadedBytes': instance.downloadedBytes,
  'checksumMatches': instance.checksumMatches,
  'signatureMatches': instance.signatureMatches,
  'installAllowed': instance.installAllowed,
  'installed': instance.installed,
  'error': ?instance.error,
};
