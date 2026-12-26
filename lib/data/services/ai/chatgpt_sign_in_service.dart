import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

enum ChatGptStep {
  idle,
  starting,

  /// The browser is open and the phone listens for its answer.
  waiting,
  finishing,
}

enum ChatGptProblem {
  notSignedIn,
  timedOut,
  noBrowser,

  /// The server did not say how the sign-in ended.
  unconfirmed,

  /// The app was stopped while the browser was open.
  interrupted,
}

/// Why a sign-in ended without an account. It holds no part of the answer.
class ChatGptSignInException implements Exception {
  const ChatGptSignInException(this.problem);

  final ChatGptProblem problem;

  @override
  String toString() => 'ChatGptSignInException(${problem.name})';
}

/// Opens the page where ChatGPT shows and limits what this app uses.
void openChatGptUsage() => unawaited(
  launchUrl(
    Uri.https('chatgpt.com', '/settings/usage'),
    mode: LaunchMode.externalApplication,
  ),
);

/// Signs in to ChatGPT through the phone's browser.
///
/// The browser returns to a small listener on this phone, which hands the raw
/// answer to the server. The server holds the secrets and makes the tokens;
/// none of them reach the phone.
class ChatGptSignInService extends GetxService {
  ChatGptSignInService({
    required AiSettingsService ai,
    required SettingsStore settings,
    Future<bool> Function(Uri url)? openBrowser,
    this.port = 1455,
    this.limit = const Duration(minutes: 10),
  }) : _ai = ai,
       _settings = settings,
       _openBrowser = openBrowser ?? _openSystemBrowser;

  static const String welcomedKey = 'ai_chatgpt_welcomed';

  /// Set while a sign-in runs. One found without a running sign-in was cut off
  /// when Android stopped the app.
  static const String runningKey = 'ai_chatgpt_signing_in';

  final AiSettingsService _ai;
  final SettingsStore _settings;
  final Future<bool> Function(Uri url) _openBrowser;

  /// The port to try first. Any free one works.
  final int port;

  /// How long the server keeps an attempt.
  final Duration limit;

  final Rx<ChatGptStep> step = ChatGptStep.idle.obs;

  _Attempt? _attempt;

  /// Whether this phone already explained how the plan is used.
  bool get welcomed => _settings.getBool(welcomedKey) ?? false;

  Future<void> markWelcomed() => _settings.set(welcomedKey, true);

  /// Whether an earlier run of the app stopped during a sign-in. True once.
  bool takeInterrupted() {
    if (_attempt != null || !(_settings.getBool(runningKey) ?? false)) {
      return false;
    }
    unawaited(_settings.remove(runningKey));
    return true;
  }

  static Future<bool> _openSystemBrowser(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  /// Runs one sign-in and ends any earlier one. False when it was cancelled;
  /// throws a [ChatGptSignInException], or the API error of the server call
  /// that failed.
  Future<bool> signIn() async {
    cancel();
    final attempt = _attempt = _Attempt();
    step.value = ChatGptStep.starting;
    try {
      final port = await attempt.bind(this.port);
      if (attempt.isOver) return false;
      final start = await _ai.startChatGpt(port);
      if (attempt.isOver) return false;
      await _settings.set(runningKey, true);
      if (attempt.isOver) {
        // Cancelled during the write, so the mark came after its removal.
        if (_attempt == null) await _settings.remove(runningKey);
        return false;
      }
      attempt.listen(start.redirectPath);
      step.value = ChatGptStep.waiting;
      if (!await _open(Uri.parse(start.authorizeUrl))) {
        throw const ChatGptSignInException(ChatGptProblem.noBrowser);
      }
      final query = await attempt.query.timeout(
        limit,
        onTimeout: () =>
            throw const ChatGptSignInException(ChatGptProblem.timedOut),
      );
      if (query == null) return false;
      step.value = ChatGptStep.finishing;
      await _finish(start.attemptId, query);
      return true;
    } catch (_) {
      // What fails after a cancel is no news to the owner.
      if (attempt.cancelled) return false;
      rethrow;
    } finally {
      attempt.end();
      if (identical(_attempt, attempt)) _rest();
    }
  }

  void _rest() {
    _attempt = null;
    step.value = ChatGptStep.idle;
    unawaited(_settings.remove(runningKey));
  }

  /// Stops waiting for the browser. An answer already on its way to the
  /// server is left to finish.
  void cancel() {
    final attempt = _attempt;
    if (attempt == null || step.value == ChatGptStep.finishing) return;
    attempt.end();
    _rest();
  }

  Future<bool> _open(Uri url) async {
    try {
      return await _openBrowser(url);
    } on PlatformException {
      return false;
    }
  }

  Future<void> _finish(String attemptId, String query) async {
    try {
      await _ai.finishChatGpt(attemptId, query);
    } on ApiException catch (error) {
      final code = error.code ?? '';
      if (code == 'ai_sign_in_needed') {
        throw const ChatGptSignInException(ChatGptProblem.notSignedIn);
      }
      if (code.startsWith('ai_')) rethrow;
      await _confirm();
    } on DioException {
      await _confirm();
    }
  }

  /// Asks the server how the sign-in ended after its reply was lost. The
  /// answer works once and may have arrived, so it is never sent again.
  Future<void> _confirm() async {
    final AiChatGpt account;
    try {
      account = (await _ai.refreshSettings()).chatgpt;
    } catch (_) {
      throw const ChatGptSignInException(ChatGptProblem.unconfirmed);
    }
    if (!account.signedIn || account.needsSignIn) {
      throw const ChatGptSignInException(ChatGptProblem.notSignedIn);
    }
  }

  @override
  void onClose() {
    _attempt?.end();
    super.onClose();
  }
}

/// The listener of one sign-in. It takes one answer and closes.
class _Attempt {
  final Completer<String?> _query = Completer<String?>();
  HttpServer? _server;
  bool _answered = false;

  /// The raw query of the browser's return; null when the attempt was ended.
  Future<String?> get query => _query.future;

  /// The attempt was ended before the browser answered.
  bool cancelled = false;

  bool get isOver => _query.isCompleted;

  Future<int> bind(int port) async {
    final host = InternetAddress.loopbackIPv4;
    HttpServer server;
    try {
      server = await HttpServer.bind(host, port);
    } on SocketException {
      server = await HttpServer.bind(host, 0);
    }
    if (isOver) {
      unawaited(server.close(force: true));
    } else {
      _server = server;
    }
    return server.port;
  }

  void listen(String path) => _server?.listen((request) {
    final response = request.response;
    if (_answered || request.method != 'GET' || request.uri.path != path) {
      response.statusCode = HttpStatus.notFound;
      unawaited(response.close());
      return;
    }
    _answered = true;
    response.headers
      ..contentType = ContentType.html
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set('Referrer-Policy', 'no-referrer');
    response.write(_page);
    // Completed after the page is written, since that closes the listener.
    void done([Object? _]) {
      if (!isOver) _query.complete(request.uri.query);
    }

    unawaited(response.close().then<void>(done, onError: done));
  });

  void end() {
    if (!isOver) {
      cancelled = true;
      _query.complete(null);
    }
    unawaited(_server?.close());
    _server = null;
  }

  static const String _page =
      '<!doctype html><html lang="en"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>Heliolytics</title><style>body{font:18px sans-serif;'
      'color-scheme:light dark;margin:20vh auto;padding:0 24px;'
      'max-width:24em}</style></head><body><h1>Go back to Heliolytics</h1>'
      '<p>You can close this page. The app finishes the rest.</p>'
      '</body></html>';
}
