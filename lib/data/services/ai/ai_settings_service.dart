import 'package:dio/dio.dart' show Response;
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The server answers, but it is a version without AI.
class AiServerTooOld implements Exception {
  const AiServerTooOld();

  @override
  String toString() => 'AiServerTooOld';
}

/// The phone signed in to another server before the answer came.
class AiServerLeft implements Exception {
  const AiServerLeft();

  @override
  String toString() => 'AiServerLeft';
}

/// The AI service the owner chose, kept on the server: its settings, the
/// connection test and the ChatGPT sign-in.
///
/// The key passes through here on its way to the server and is not kept.
/// Every call that can carry one is sent as a secret request, which the log
/// never sees.
class AiSettingsService extends ApiService {
  AiSettingsService(super.server, {super.dio, super.policy}) {
    server.status.listen((_) {
      if (server.account == _account) return;
      _account = server.account;
      settings.value = null;
    });
  }

  static const String path = '/api/ai/settings';
  static const String testPath = '/api/ai/test';
  static const String modelsPath = '/api/ai/models';
  static const String chatGptPath = '/api/ai/chatgpt';

  /// The server tries a model for up to 45 seconds.
  static const Duration testLimit = Duration(seconds: 60);

  /// The server [settings] belong to.
  late String _account = server.account;

  /// The settings as last read or written; null before the first read.
  final Rxn<AiSettings> settings = Rxn<AiSettings>();

  /// Moves on every write, so a read that started before it cannot bring the
  /// old settings back.
  int _writes = 0;

  /// Reads the settings into [settings]. Throws [AiServerTooOld] when the
  /// server has no AI.
  Future<AiSettings> refreshSettings() async {
    final account = server.account;
    final writes = _writes;
    final Map<String, dynamic> data;
    try {
      data = await getJsonObject(path);
    } on ApiException catch (error) {
      if (error.isUnservedRoute) throw const AiServerTooOld();
      rethrow;
    }
    if (account != server.account) return refreshSettings();
    final fresh = parseModel(path, () => AiSettings.fromJson(data));
    final current = settings.value;
    if (writes != _writes && current != null) return current;
    return settings.value = fresh;
  }

  /// Tests [model] at [connection] and saves both only when every check
  /// passed.
  Future<AiSaveResult> save(AiConnection connection, String model) async {
    final data = await _write(
      path,
      method: 'PUT',
      body: {...connection.toBody(), 'model': model},
      secret: true,
      limit: testLimit,
    );
    final result = parseModel(path, () => AiSaveResult.fromJson(data));
    _keep(result.settings);
    return result;
  }

  /// Tests the saved settings again.
  Future<AiChecks> test() async {
    final data = await _write(testPath, method: 'POST', limit: testLimit);
    return parseModel(
      testPath,
      () => AiChecks.fromJson(data['checks'] as Map<String, dynamic>),
    );
  }

  /// The models the service at [connection] offers.
  Future<List<AiModel>> models(AiConnection connection) async {
    final data = await _write(
      modelsPath,
      method: 'POST',
      body: connection.toBody(),
      secret: true,
      limit: testLimit,
    );
    return parseModel(
      modelsPath,
      () => [
        for (final item in requireList(data, 'models', modelsPath))
          AiModel.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// Turns AI or the briefs on or off.
  Future<AiSettings> setSwitches({bool? enabled, bool? briefs}) async {
    final data = await _write(
      path,
      method: 'PATCH',
      body: {'enabled': ?enabled, 'briefs': ?briefs},
    );
    return _keep(parseModel(path, () => AiSettings.fromJson(data)));
  }

  /// Erases the settings, the key and the ChatGPT sign-in. Chats stay.
  Future<void> remove() async {
    await _delete(path);
    final current = settings.value;
    if (current != null) _keep(current.erased);
  }

  /// Opens a ChatGPT sign-in that returns to [port] on this phone.
  Future<AiChatGptStart> startChatGpt(int port) async {
    const path = '$chatGptPath/start';
    final data = await _write(path, method: 'POST', body: {'port': port});
    return parseModel(path, () => AiChatGptStart.fromJson(data));
  }

  /// Hands the raw callback [query] to the server, which finishes the
  /// sign-in. Returns the account's email.
  Future<String?> finishChatGpt(String attemptId, String query) async {
    const path = '$chatGptPath/finish';
    final data = await _write(
      path,
      method: 'POST',
      body: {'attemptId': attemptId, 'query': query},
      secret: true,
      limit: testLimit,
    );
    final email = parseModel(path, () => data['email'] as String?);
    _keepChatGpt(AiChatGpt(signedIn: true, email: email, needsSignIn: false));
    return email;
  }

  /// Notes that ChatGPT refused the stored sign-in. The settings the server
  /// sends may still call it good.
  void endChatGpt() => _keepChatGpt(
    AiChatGpt(
      signedIn: false,
      email: settings.value?.chatgpt.email,
      needsSignIn: true,
    ),
  );

  Future<void> signOutChatGpt() async {
    await _delete(chatGptPath);
    _keepChatGpt(const AiChatGpt(signedIn: false, needsSignIn: false));
  }

  AiSettings _keep(AiSettings value) {
    _writes++;
    return settings.value = value;
  }

  void _keepChatGpt(AiChatGpt value) {
    final current = settings.value;
    if (current != null) _keep(current.withChatGpt(value));
  }

  Future<Map<String, dynamic>> _write(
    String path, {
    required String method,
    Map<String, dynamic>? body,
    bool secret = false,
    Duration? limit,
  }) async {
    final response = await _sendHere(
      path,
      method: method,
      body: body,
      secret: secret,
      limit: limit,
    );
    return decodeJsonObject(path, response);
  }

  Future<void> _delete(String path) async {
    final response = await _sendHere(path, method: 'DELETE');
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }

  /// Throws [AiServerLeft] when the answer is about another server than the
  /// phone uses now, so nothing of it reaches [settings].
  Future<Response<dynamic>> _sendHere(
    String path, {
    required String method,
    Map<String, dynamic>? body,
    bool secret = false,
    Duration? limit,
  }) async {
    final account = server.account;
    final request = await buildWrite(path, method: method, body: body);
    final response = await send(request, secret: secret, receiveLimit: limit);
    if (account != server.account) throw const AiServerLeft();
    return response;
  }
}
