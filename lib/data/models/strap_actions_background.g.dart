// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_actions_background.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapActionsBackground _$StrapActionsBackgroundFromJson(
  Map<String, dynamic> json,
) => StrapActionsBackground(
  linked: json['linked'] as bool?,
  supported: json['supported'] as bool?,
  reconnectTries: (json['reconnectTries'] as num?)?.toInt(),
  reconnectDelaySeconds: (json['reconnectDelaySeconds'] as num?)?.toInt(),
);

Map<String, dynamic> _$StrapActionsBackgroundToJson(
  StrapActionsBackground instance,
) => <String, dynamic>{
  'linked': ?instance.linked,
  'supported': ?instance.supported,
  'reconnectTries': ?instance.reconnectTries,
  'reconnectDelaySeconds': ?instance.reconnectDelaySeconds,
};
