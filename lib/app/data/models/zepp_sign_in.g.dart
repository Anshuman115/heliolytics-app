// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'zepp_sign_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ZeppSignInCapability _$ZeppSignInCapabilityFromJson(
  Map<String, dynamic> json,
) => ZeppSignInCapability(available: json['available'] as bool);

Map<String, dynamic> _$ZeppSignInCapabilityToJson(
  ZeppSignInCapability instance,
) => <String, dynamic>{'available': instance.available};

ZeppDevice _$ZeppDeviceFromJson(Map<String, dynamic> json) => ZeppDevice(
  name: json['name'] as String,
  mac: json['mac'] as String,
  authKey: json['authKey'] as String?,
);

Map<String, dynamic> _$ZeppDeviceToJson(ZeppDevice instance) =>
    <String, dynamic>{
      'name': instance.name,
      'mac': instance.mac,
      'authKey': ?instance.authKey,
    };

ZeppAccount _$ZeppAccountFromJson(Map<String, dynamic> json) => ZeppAccount(
  devices: (json['devices'] as List<dynamic>)
      .map((e) => ZeppDevice.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$ZeppAccountToJson(ZeppAccount instance) =>
    <String, dynamic>{
      'devices': instance.devices.map((e) => e.toJson()).toList(),
    };
