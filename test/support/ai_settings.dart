import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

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
AiSettings aiChatGpt({
  bool signedIn = true,
  bool needsSignIn = false,
  bool briefs = true,
}) => aiConfigured(
  briefs: briefs,
  service: chatGptServiceId,
  baseUrl: null,
  host: 'api.openai.com',
  model: 'gpt-5.5',
  keyHint: null,
  chatgpt: AiChatGpt(
    signedIn: signedIn && !needsSignIn,
    email: signedIn || needsSignIn ? 'me@example.com' : null,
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

/// Answers each request with the next reply and keeps what was asked.
class AiTestServer implements HttpClientAdapter {
  final List<RequestOptions> asked = [];
  final List<Object?> bodies = [];
  final List<FutureOr<(int, Object?)> Function()> replies = [];

  void reply(int status, [Object? body]) => replies.add(() => (status, body));

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options);
    final sent = requestStream == null
        ? const <int>[]
        : [await for (final part in requestStream) ...part];
    bodies.add(sent.isEmpty ? null : jsonDecode(utf8.decode(sent)));
    final (status, body) = await replies.removeAt(0)();
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
    );
  }

  @override
  void close({bool force = false}) {}
}
