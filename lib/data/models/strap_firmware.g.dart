// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_firmware.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapFirmware _$StrapFirmwareFromJson(Map<String, dynamic> json) =>
    StrapFirmware(
      installedVersion: json['installedVersion'] as String?,
      availableVersion: json['availableVersion'] as String?,
      downloadBytes: (json['downloadBytes'] as num?)?.toInt(),
      installMinutes: (json['installMinutes'] as num?)?.toInt(),
      releaseNote: json['releaseNote'] as String?,
      installPct: (json['installPct'] as num?)?.toInt(),
      error: json['error'] as String?,
      lastCheckedAt: _$JsonConverterFromJson<String, DateTime>(
        json['lastCheckedAt'],
        const UtcDateTimeConverter().fromJson,
      ),
    );

Map<String, dynamic> _$StrapFirmwareToJson(StrapFirmware instance) =>
    <String, dynamic>{
      'installedVersion': ?instance.installedVersion,
      'availableVersion': ?instance.availableVersion,
      'downloadBytes': ?instance.downloadBytes,
      'installMinutes': ?instance.installMinutes,
      'releaseNote': ?instance.releaseNote,
      'installPct': ?instance.installPct,
      'error': ?instance.error,
      'lastCheckedAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.lastCheckedAt,
        const UtcDateTimeConverter().toJson,
      ),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
