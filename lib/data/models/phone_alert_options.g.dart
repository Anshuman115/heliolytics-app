// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_alert_options.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PhoneAlertOptions _$PhoneAlertOptionsFromJson(Map<String, dynamic> json) =>
    PhoneAlertOptions(
      quietHours: json['quietHours'] == null
          ? null
          : QuietHours.fromJson(json['quietHours'] as Map<String, dynamic>),
      callsToo: json['callsToo'] as bool?,
      callBuzz: json['callBuzz'] == null
          ? null
          : CallBuzz.fromJson(json['callBuzz'] as Map<String, dynamic>),
      appBuzz: json['appBuzz'] == null
          ? null
          : AppBuzz.fromJson(json['appBuzz'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$PhoneAlertOptionsToJson(PhoneAlertOptions instance) =>
    <String, dynamic>{
      'quietHours': ?instance.quietHours?.toJson(),
      'callsToo': ?instance.callsToo,
      'callBuzz': ?instance.callBuzz?.toJson(),
      'appBuzz': ?instance.appBuzz?.toJson(),
    };

QuietHours _$QuietHoursFromJson(Map<String, dynamic> json) => QuietHours(
  enabled: json['enabled'] as bool?,
  from: json['from'] as String?,
  to: json['to'] as String?,
);

Map<String, dynamic> _$QuietHoursToJson(QuietHours instance) =>
    <String, dynamic>{
      'enabled': ?instance.enabled,
      'from': ?instance.from,
      'to': ?instance.to,
    };

CallBuzz _$CallBuzzFromJson(Map<String, dynamic> json) => CallBuzz(
  length: json['length'] as String?,
  pulsed: json['pulsed'] as bool?,
);

Map<String, dynamic> _$CallBuzzToJson(CallBuzz instance) => <String, dynamic>{
  'length': ?instance.length,
  'pulsed': ?instance.pulsed,
};

AppBuzz _$AppBuzzFromJson(Map<String, dynamic> json) => AppBuzz(
  preset: json['preset'] as String?,
  presets: (json['presets'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(
      k,
      (e as List<dynamic>).map((e) => (e as num).toInt()).toList(),
    ),
  ),
  customOnMs: (json['customOnMs'] as num?)?.toInt(),
  customOffMs: (json['customOffMs'] as num?)?.toInt(),
);

Map<String, dynamic> _$AppBuzzToJson(AppBuzz instance) => <String, dynamic>{
  'preset': ?instance.preset,
  'presets': ?instance.presets,
  'customOnMs': ?instance.customOnMs,
  'customOffMs': ?instance.customOffMs,
};
