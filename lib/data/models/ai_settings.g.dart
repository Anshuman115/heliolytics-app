// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_settings.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiService _$AiServiceFromJson(Map<String, dynamic> json) => AiService(
  id: json['id'] as String,
  name: json['name'] as String,
  baseUrl: json['baseUrl'] as String,
  needsKey: json['needsKey'] as bool,
);

Map<String, dynamic> _$AiServiceToJson(AiService instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'baseUrl': instance.baseUrl,
  'needsKey': instance.needsKey,
};

AiChatGpt _$AiChatGptFromJson(Map<String, dynamic> json) => AiChatGpt(
  signedIn: json['signedIn'] as bool,
  needsSignIn: json['needsSignIn'] as bool,
  email: json['email'] as String?,
);

Map<String, dynamic> _$AiChatGptToJson(AiChatGpt instance) => <String, dynamic>{
  'signedIn': instance.signedIn,
  'email': instance.email,
  'needsSignIn': instance.needsSignIn,
};

AiSettings _$AiSettingsFromJson(Map<String, dynamic> json) => AiSettings(
  enabled: json['enabled'] as bool,
  configured: json['configured'] as bool,
  briefs: json['briefs'] as bool,
  keyReadable: json['keyReadable'] as bool,
  headerNames: (json['headerNames'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  chatgpt: AiChatGpt.fromJson(json['chatgpt'] as Map<String, dynamic>),
  services: (json['services'] as List<dynamic>)
      .map((e) => AiService.fromJson(e as Map<String, dynamic>))
      .toList(),
  service: json['service'] as String?,
  baseUrl: json['baseUrl'] as String?,
  host: json['host'] as String?,
  model: json['model'] as String?,
  keyHint: json['keyHint'] as String?,
  testedAt: json['testedAt'] == null
      ? null
      : DateTime.parse(json['testedAt'] as String),
);

Map<String, dynamic> _$AiSettingsToJson(AiSettings instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'configured': instance.configured,
      'briefs': instance.briefs,
      'service': instance.service,
      'baseUrl': instance.baseUrl,
      'host': instance.host,
      'model': instance.model,
      'keyHint': instance.keyHint,
      'keyReadable': instance.keyReadable,
      'headerNames': instance.headerNames,
      'testedAt': instance.testedAt?.toIso8601String(),
      'chatgpt': instance.chatgpt.toJson(),
      'services': instance.services.map((e) => e.toJson()).toList(),
    };

AiChecks _$AiChecksFromJson(Map<String, dynamic> json) => AiChecks(
  connected: json['connected'] as bool,
  model: json['model'] as bool,
  streams: json['streams'] as bool,
  tools: json['tools'] as bool,
  millis: (json['millis'] as num).toInt(),
  code: json['code'] as String?,
);

Map<String, dynamic> _$AiChecksToJson(AiChecks instance) => <String, dynamic>{
  'connected': instance.connected,
  'model': instance.model,
  'streams': instance.streams,
  'tools': instance.tools,
  'millis': instance.millis,
  'code': instance.code,
};

AiSaveResult _$AiSaveResultFromJson(Map<String, dynamic> json) => AiSaveResult(
  saved: json['saved'] as bool,
  checks: AiChecks.fromJson(json['checks'] as Map<String, dynamic>),
  settings: AiSettings.fromJson(json['settings'] as Map<String, dynamic>),
);

Map<String, dynamic> _$AiSaveResultToJson(AiSaveResult instance) =>
    <String, dynamic>{
      'saved': instance.saved,
      'checks': instance.checks.toJson(),
      'settings': instance.settings.toJson(),
    };

AiModel _$AiModelFromJson(Map<String, dynamic> json) =>
    AiModel(id: json['id'] as String, name: json['name'] as String);

Map<String, dynamic> _$AiModelToJson(AiModel instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
};

AiChatGptStart _$AiChatGptStartFromJson(Map<String, dynamic> json) =>
    AiChatGptStart(
      attemptId: json['attemptId'] as String,
      authorizeUrl: json['authorizeUrl'] as String,
      redirectPath: json['redirectPath'] as String,
    );

Map<String, dynamic> _$AiChatGptStartToJson(AiChatGptStart instance) =>
    <String, dynamic>{
      'attemptId': instance.attemptId,
      'authorizeUrl': instance.authorizeUrl,
      'redirectPath': instance.redirectPath,
    };
