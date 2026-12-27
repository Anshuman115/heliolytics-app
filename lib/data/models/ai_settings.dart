import 'package:json_annotation/json_annotation.dart';

part 'ai_settings.g.dart';

/// The service id of a ChatGPT sign-in. The server does not list it with the
/// services that take an address and a key.
const String chatGptServiceId = 'chatgpt';

/// One AI service the owner can pick. [baseUrl] is empty when the owner must
/// type the address.
@JsonSerializable()
class AiService {
  const AiService({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.needsKey,
  });

  final String id;
  final String name;
  final String baseUrl;
  final bool needsKey;

  factory AiService.fromJson(Map<String, dynamic> json) =>
      _$AiServiceFromJson(json);

  Map<String, dynamic> toJson() => _$AiServiceToJson(this);
}

/// The server's ChatGPT sign-in. The tokens stay on the server.
@JsonSerializable()
class AiChatGpt {
  const AiChatGpt({
    required this.signedIn,
    required this.needsSignIn,
    this.email,
  });

  final bool signedIn;
  final String? email;

  /// The sign-in stopped working and the owner must sign in again.
  final bool needsSignIn;

  factory AiChatGpt.fromJson(Map<String, dynamic> json) =>
      _$AiChatGptFromJson(json);

  Map<String, dynamic> toJson() => _$AiChatGptToJson(this);
}

/// `GET /api/ai/settings`: the AI service the owner chose, without its key.
@JsonSerializable()
class AiSettings {
  const AiSettings({
    required this.enabled,
    required this.configured,
    required this.briefs,
    required this.keyReadable,
    required this.headerNames,
    required this.chatgpt,
    required this.services,
    this.service,
    this.baseUrl,
    this.host,
    this.model,
    this.keyHint,
    this.testedAt,
  });

  final bool enabled;
  final bool configured;
  final bool briefs;
  final String? service;
  final String? baseUrl;

  /// The host that receives the data.
  final String? host;
  final String? model;

  /// The last four characters of the stored key.
  final String? keyHint;

  /// False when the server holds a key it can no longer decrypt.
  final bool keyReadable;
  final List<String> headerNames;
  final DateTime? testedAt;
  final AiChatGpt chatgpt;
  final List<AiService> services;

  bool get usesChatGpt => service == chatGptServiceId;

  /// A service is saved, but it cannot answer until the owner acts.
  bool get needsAttention =>
      service != null &&
      (!keyReadable ||
          (usesChatGpt && (chatgpt.needsSignIn || !chatgpt.signedIn)));

  /// Questions can be asked now.
  bool get ready => enabled && configured && !needsAttention;

  /// These settings after everything on the server was erased.
  AiSettings get erased => AiSettings(
    enabled: false,
    configured: false,
    briefs: true,
    keyReadable: true,
    headerNames: const [],
    chatgpt: const AiChatGpt(signedIn: false, needsSignIn: false),
    services: services,
  );

  AiSettings withChatGpt(AiChatGpt value) => AiSettings(
    enabled: enabled,
    configured: configured,
    briefs: briefs,
    service: service,
    baseUrl: baseUrl,
    host: host,
    model: model,
    keyHint: keyHint,
    keyReadable: keyReadable,
    headerNames: headerNames,
    testedAt: testedAt,
    chatgpt: value,
    services: services,
  );

  factory AiSettings.fromJson(Map<String, dynamic> json) =>
      _$AiSettingsFromJson(json);

  Map<String, dynamic> toJson() => _$AiSettingsToJson(this);
}

/// The four things the server tried with made-up data, in the order it tried
/// them. [code] names the first one that failed.
@JsonSerializable()
class AiChecks {
  const AiChecks({
    required this.connected,
    required this.model,
    required this.streams,
    required this.tools,
    required this.millis,
    this.code,
  });

  final bool connected;
  final bool model;
  final bool streams;
  final bool tools;
  final int millis;
  final String? code;

  bool get passed => connected && model && streams && tools;

  factory AiChecks.fromJson(Map<String, dynamic> json) =>
      _$AiChecksFromJson(json);

  Map<String, dynamic> toJson() => _$AiChecksToJson(this);
}

/// The answer to a save: [saved] is false when a check failed, and
/// [settings] are then the ones from before.
@JsonSerializable()
class AiSaveResult {
  const AiSaveResult({
    required this.saved,
    required this.checks,
    required this.settings,
  });

  final bool saved;
  final AiChecks checks;
  final AiSettings settings;

  factory AiSaveResult.fromJson(Map<String, dynamic> json) =>
      _$AiSaveResultFromJson(json);

  Map<String, dynamic> toJson() => _$AiSaveResultToJson(this);
}

/// One model a service offers.
@JsonSerializable()
class AiModel {
  const AiModel({required this.id, required this.name});

  final String id;
  final String name;

  factory AiModel.fromJson(Map<String, dynamic> json) =>
      _$AiModelFromJson(json);

  Map<String, dynamic> toJson() => _$AiModelToJson(this);
}

/// A ChatGPT sign-in the server opened: the page for the browser and the path
/// that page returns to on this phone.
@JsonSerializable()
class AiChatGptStart {
  const AiChatGptStart({
    required this.attemptId,
    required this.authorizeUrl,
    required this.redirectPath,
  });

  final String attemptId;
  final String authorizeUrl;
  final String redirectPath;

  factory AiChatGptStart.fromJson(Map<String, dynamic> json) =>
      _$AiChatGptStartFromJson(json);

  Map<String, dynamic> toJson() => _$AiChatGptStartToJson(this);
}

/// A service and address to try. It has no `toString`, so printing it cannot
/// show the key.
class AiConnection {
  const AiConnection({
    required this.service,
    this.baseUrl = '',
    this.key,
    this.headers,
  });

  final String service;
  final String baseUrl;

  /// Null uses the stored key, which the server allows only for the stored
  /// service and address.
  final String? key;

  /// Null keeps the stored headers, under the same rule as [key].
  final Map<String, String>? headers;

  Map<String, dynamic> toBody() => {
    'service': service,
    if (service != chatGptServiceId) ...{
      'baseUrl': baseUrl,
      'key': ?key,
      'headers': ?headers,
    },
  };
}
