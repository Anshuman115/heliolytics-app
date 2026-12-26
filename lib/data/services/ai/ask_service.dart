import 'dart:async';

import 'package:get/get.dart' hide Response;

import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/ai/answer_feed.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_path.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';

/// The chats kept on the server: asking, following an answer while it is
/// written, and deleting.
///
/// Every call that carries a question or an answer is sent as a secret
/// request, so its text never reaches the log.
class AskService extends ApiService {
  AskService(super.server, {super.dio, super.policy});

  static const String chatsPath = '/api/ai/chats';
  static const String messagesPath = '/api/ai/messages';

  /// The longest question the server takes, in characters.
  static const int maxQuestion = 2000;

  /// The demo chat that answers a question the demo has no answer for.
  static const String _demoFallback = 'sample';

  /// A chat read again after its answer ended must not get the earlier reply.
  @override
  bool get shareReads => false;

  static String _chatPath(String id) => '$chatsPath/${ApiPath.segment(id)}';

  static String _messagePath(String id, String action) =>
      '$messagesPath/${ApiPath.segment(id)}/$action';

  /// The past chats, newest first.
  Future<List<AiChatSummary>> chats() async {
    final data = await getJsonObject(chatsPath, secret: true);
    return parseModel(
      chatsPath,
      () => [
        for (final item in requireList(data, 'chats', chatsPath))
          AiChatSummary.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  Future<AiChat> chat(String id) async {
    final path = _chatPath(id);
    final data = await getJsonObject(path, secret: true);
    return parseModel(path, () => AiChat.fromJson(data));
  }

  /// Asks [text] in the chat [chatId], or in a new chat.
  Future<AiAsked> ask(String text, {String? chatId}) async {
    if (demo) return _demoAsk(text);
    return _start(
      chatId == null ? chatsPath : '${_chatPath(chatId)}/messages',
      {'text': text},
    );
  }

  /// Writes a stopped or failed answer again, under the same id.
  Future<AiAsked> retry(String answerId) =>
      _start(_messagePath(answerId, 'retry'), null);

  /// Ends a running answer. Its text so far stays.
  Future<void> stop(String answerId) =>
      _write(_messagePath(answerId, 'stop'), method: 'POST');

  /// The answer [answerId] as the server writes it, to its end. See
  /// [AnswerFeed] for lost connections.
  Stream<AnswerEvent> answer(String answerId) {
    if (demo) return _demoAnswer(answerId);
    final path = _messagePath(answerId, 'stream');
    return AnswerFeed((cancel) => openStream(path, cancel)).events;
  }

  /// Deletes a chat on the server and its copy on this phone.
  Future<void> deleteChat(String id) async {
    final path = _chatPath(id);
    await _write(path, method: 'DELETE');
    await _forget('${RegExp.escape(path)}\$');
    await _forget('${RegExp.escape(chatsPath)}\$');
  }

  Future<void> deleteAll() async {
    await _write(chatsPath, method: 'DELETE');
    await _forget(RegExp.escape(chatsPath));
  }

  Future<void> _forget(String pattern) async {
    if (!Get.isRegistered<ConnectivityState>()) return;
    await Get.find<ConnectivityState>().store.deleteFromPath(RegExp(pattern));
  }

  Future<AiAsked> _start(String path, Map<String, dynamic>? body) async {
    final response = await send(await buildJsonPost(path, body), secret: true);
    final data = decodeJsonObject(path, response);
    return parseModel(path, () => AiAsked.fromJson(data));
  }

  Future<void> _write(String path, {required String method}) async {
    final response = await send(await buildWrite(path, method: method));
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }

  Future<AiAsked> _demoAsk(String text) async {
    final known = (await chats()).where((chat) => chat.title == text);
    final id = known.isEmpty ? _demoFallback : known.first.id;
    return AiAsked(chatId: id, questionId: '$id-question', answerId: id);
  }

  Stream<AnswerEvent> _demoAnswer(String id) async* {
    yield AnswerDone((await chat(id)).messages.last);
  }
}
