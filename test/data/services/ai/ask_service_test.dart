import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart'
    show MemCacheStore;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import '../../../support/ai_chats.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

const _secret = 'my resting heart rate';

void main() {
  late HttpServer http;
  late ConnectivityState connectivity;
  late ServerConnection connection;
  late AskService service;
  late Map<String, FutureOr<void> Function(HttpRequest)> routes;

  setUp(() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    routes = {};
    http.listen((request) async {
      final route = routes['${request.method} ${request.uri.path}'];
      if (route == null) {
        request.response.statusCode = 404;
      } else {
        await route(request);
      }
      await request.response.close();
    });
    connectivity = Get.put(ConnectivityState(store: MemCacheStore()));
    connection = testServer(url: 'http://127.0.0.1:${http.port}');
    service = AskService(
      connection,
      dio: Dio()..interceptors.add(AppLogger.instance.httpLogInterceptor),
    );
  });

  tearDown(() async {
    await http.close(force: true);
    resetGetx();
  });

  void reply(String route, int status, [Object? body]) =>
      routes[route] = (request) {
        request.response.statusCode = status;
        if (body != null) request.response.write(jsonEncode(body));
      };

  test('a question and its live answer are never logged or saved', () async {
    final logged = <String>[];
    final log = AppLogger.instance.talker.stream.listen(
      (entry) =>
          logged.add('${entry.generateTextMessage()} ${jsonEncode('$entry')}'),
    );
    String? asked;
    routes['POST /api/ai/chats'] = (request) async {
      asked = await utf8.decodeStream(request);
      request.response
        ..statusCode = 202
        ..write('{"chatId":"c1","questionId":"q1","answerId":"a1"}');
    };
    routes['GET /api/ai/messages/a1/stream'] = (request) {
      expect(request.headers.value('authorization'), 'Bearer $testToken');
      request.response
        ..headers.contentType = ContentType('text', 'event-stream')
        ..headers.set('cache-control', 'max-age=600')
        ..write(sse('delta', {'text': _secret}))
        ..write(sse('done', aiAnswer(text: _secret).toJson()));
    };

    final ids = await service.ask(_secret);
    final events = await service.answer(ids.answerId).toList();
    await log.cancel();

    expect(jsonDecode(asked!), {'text': _secret});
    expect((events.last as AnswerDone).message.text, _secret);
    expect(logged.join(), isNot(contains(_secret)));
    expect(
      [for (final entry in AppLogger.instance.talker.history) '$entry'].join(),
      isNot(contains(_secret)),
    );
    expect(await connectivity.store.getFromPath(RegExp('stream')), isEmpty);
  });

  test('cancelling the live answer closes its connection', () async {
    final raw = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(raw.close);
    final closed = Completer<void>();
    raw.listen((socket) {
      socket.listen((_) {
        socket.write(
          'HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\n\r\n'
          '${sse('snapshot', aiAnswer(running: true).toJson())}',
        );
      }, onDone: closed.complete);
    });
    final live = AskService(
      testServer(url: 'http://127.0.0.1:${raw.port}'),
      dio: Dio(),
    );
    final first = Completer<void>();
    final following = live.answer('a1').listen((_) => first.complete());

    await first.future;
    await following.cancel();

    await closed.future.timeout(const Duration(seconds: 5));
  });

  test('a refused live answer carries the server code', () async {
    reply('GET /api/ai/messages/a1/stream', 401, {
      'error': {'code': 'unauthorized', 'message': 'no'},
    });

    await expectLater(
      service.answer('a1'),
      emitsError(
        isA<ApiException>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );
    expect(connection.status.value, isNot(ServerStatus.signedIn));
  });

  test('a follow-up, a stop and a retry use the ids of the chat', () async {
    const ids = {'chatId': 'c1', 'questionId': 'q2', 'answerId': 'a2'};
    reply('POST /api/ai/chats/c1/messages', 202, ids);
    reply('POST /api/ai/messages/a2/retry', 202, ids);
    reply('POST /api/ai/messages/a2/stop', 204);

    expect((await service.ask('And sleep?', chatId: 'c1')).answerId, 'a2');
    expect((await service.retry('a2')).questionId, 'q2');
    await service.stop('a2');
  });

  test('a deleted chat leaves no copy on the phone', () async {
    AiChat chat(String id) => AiChat(
      id: id,
      title: id,
      messages: [aiAnswer(text: _secret)],
    );
    for (final id in ['c1', 'c10']) {
      reply('GET /api/ai/chats/$id', 200, chat(id).toJson());
      reply('DELETE /api/ai/chats/$id', 204);
      await service.chat(id);
    }
    reply('GET /api/ai/chats', 200, {'chats': <Object>[]});
    reply('DELETE /api/ai/chats', 204);
    await service.chats();
    Future<int> saved(String path) async =>
        (await connectivity.store.getFromPath(RegExp('$path\$'))).length;
    expect(await saved('/chats/c1'), 1);

    await service.deleteChat('c1');
    expect(await saved('/chats/c1'), 0);
    expect(await saved('/chats'), 0);
    expect(await saved('/chats/c10'), 1);

    await service.deleteAll();
    expect(await saved('/chats/c10'), 0);
  });

  test('the demo answers its own questions and says so for others', () async {
    String file(String name) =>
        File('assets/fixtures/demo/$name').readAsStringSync();
    final demo = AskService(testServer())
      ..demo = true
      ..fixtures = FixtureStore(
        bundle: MemoryAssetBundle({
          for (final name in [
            'ai-chats.json',
            'ai-chats-recovery.json',
            'ai-chats-sleep.json',
            'ai-chats-sample.json',
          ])
            'assets/fixtures/demo/$name': file(name),
        }),
      );
    Future<AiMessage> answerTo(String question) async {
      final asked = await demo.ask(question);
      final last = await demo.answer(asked.answerId).last;
      return (last as AnswerDone).message;
    }

    for (final chat in await demo.chats()) {
      expect((await demo.chat(chat.id)).messages, hasLength(2));
      expect((await answerTo(chat.title)).sources, isNotEmpty);
    }
    expect((await answerTo('Anything else?')).text, contains('sample data'));
  });
}
