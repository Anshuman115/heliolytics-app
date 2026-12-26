import 'package:heliolytics/data/models/ai_settings.dart';

const List<AiService> aiServices = [
  AiService(id: 'bifrost', name: 'Bifrost', baseUrl: '', needsKey: true),
  AiService(
    id: 'openrouter',
    name: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    needsKey: true,
  ),
  AiService(id: 'ollama', name: 'Ollama', baseUrl: '', needsKey: false),
  AiService(id: 'custom', name: 'Custom', baseUrl: '', needsKey: true),
];

const AiChatGpt aiSignedOut = AiChatGpt(signedIn: false, needsSignIn: false);

/// A server with AI and nothing set up.
const AiSettings aiUnset = AiSettings(
  enabled: false,
  configured: false,
  briefs: true,
  keyReadable: true,
  headerNames: [],
  chatgpt: aiSignedOut,
  services: aiServices,
);

/// A saved service, on by default.
AiSettings aiConfigured({
  bool enabled = true,
  bool configured = true,
  bool briefs = true,
  String service = 'bifrost',
  String? baseUrl = 'https://bifrost.example.com/v1',
  String? host = 'bifrost.example.com',
  String model = 'deepseek/deepseek-v4.1-flash',
  String? keyHint = 'abcd',
  bool keyReadable = true,
  List<String> headerNames = const [],
  AiChatGpt chatgpt = aiSignedOut,
}) => AiSettings(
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
  testedAt: DateTime.utc(2026, 12, 26, 10),
  chatgpt: chatgpt,
  services: aiServices,
);

/// A saved ChatGPT sign-in.
AiSettings aiChatGpt({bool signedIn = true, bool needsSignIn = false}) =>
    aiConfigured(
      service: chatGptServiceId,
      baseUrl: null,
      host: 'chatgpt.com',
      model: 'gpt-5.5',
      keyHint: null,
      chatgpt: AiChatGpt(
        signedIn: signedIn,
        email: signedIn ? 'me@example.com' : null,
        needsSignIn: needsSignIn,
      ),
    );

const AiChecks aiPassed = AiChecks(
  connected: true,
  model: true,
  streams: true,
  tools: true,
  millis: 1240,
);
