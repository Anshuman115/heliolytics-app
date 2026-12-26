import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:talker/talker.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';

import '../../../support/ai_settings.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/test_server.dart';

const _key = 'sk-SENTINEL-KEY-abcd';
const _connection = AiConnection(
  service: 'bifrost',
  baseUrl: 'https://bifrost.example.com/v1',
  key: _key,
);

(AiSettingsService, AiTestServer) _service() {
  final server = AiTestServer();
  final dio = Dio(BaseOptions(receiveTimeout: const Duration(seconds: 30)))
    ..httpClientAdapter = server
    ..interceptors.add(AppLogger.instance.httpLogInterceptor);
  return (AiSettingsService(testServer(), dio: dio), server);
}

Map<String, dynamic> _error(String code) => {
  'error': {'code': code, 'message': 'x'},
};

void main() {
  test('unset settings parse and are not ready', () async {
    final (service, server) = _service();
    server.reply(200, aiUnset.toJson());

    final settings = await service.refreshSettings();

    expect(service.settings.value, same(settings));
    expect(settings.ready, isFalse);
    expect(settings.needsAttention, isFalse);
    expect(settings.services.first.name, 'Bifrost');
  });

  test('another server never shows the settings of the first', () async {
    final (service, server) = _service();
    Get.put(service);
    addTearDown(resetGetx);
    Future<void> signIn(String serverId) => service.server.signedIn(
      origin: Uri.parse('https://example.test'),
      serverId: serverId,
      token: 'hlt_new',
    );
    server.reply(200, aiConfigured().toJson());
    await service.refreshSettings();

    await signIn('server-a');
    expect(service.settings.value, isNotNull);
    await signIn('server-b');
    expect(service.settings.value, isNull);

    // The first server answers after the phone moved on.
    final late = Completer<(int, Object?)>();
    server.replies.add(() => late.future);
    server.reply(200, aiUnset.toJson());
    final read = service.refreshSettings();
    await pumpEventQueue();
    await signIn('server-c');
    late.complete((200, aiConfigured().toJson()));

    expect((await read).configured, isFalse);
    expect(service.settings.value?.configured, isFalse);
  });

  test('a write to a server the phone has left keeps nothing', () async {
    final (service, server) = _service();
    Future<void> signIn(String serverId) => service.server.signedIn(
      origin: Uri.parse('https://example.test'),
      serverId: serverId,
      token: 'hlt_new',
    );
    var next = 0;
    for (final write in <Future<Object?> Function()>[
      () => service.setSwitches(enabled: true),
      () async {
        await service.remove();
        return null;
      },
    ]) {
      final late = Completer<(int, Object?)>();
      server.replies.add(() => late.future);
      final writing = expectLater(write(), throwsA(isA<AiServerLeft>()));
      await pumpEventQueue();
      await signIn('server-new-${next++}');
      server.reply(200, aiChatGpt().toJson());
      await service.refreshSettings();
      late.complete((200, aiConfigured().toJson()));
      await writing;

      expect(service.settings.value?.usesChatGpt, isTrue);
    }
  });

  test('ready needs AI on, a readable key and a working sign-in', () {
    expect(aiConfigured().ready, isTrue);
    expect(aiConfigured(enabled: false).ready, isFalse);
    expect(aiConfigured(keyReadable: false).ready, isFalse);
    expect(aiConfigured(keyReadable: false).needsAttention, isTrue);
    expect(
      aiConfigured(keyReadable: false, configured: false).needsAttention,
      isTrue,
    );
    expect(aiChatGpt().ready, isTrue);
    expect(aiChatGpt(needsSignIn: true).needsAttention, isTrue);
    expect(aiChatGpt(signedIn: false).needsAttention, isTrue);
  });

  test('a server without the route is too old', () async {
    for (final body in [null, _error('not_found')]) {
      final (service, server) = _service();
      server.reply(404, body);

      await expectLater(
        service.refreshSettings(),
        throwsA(isA<AiServerTooOld>()),
      );
      expect(service.settings.value, isNull);
    }
  });

  test('any other failure is not a server that is too old', () async {
    final (service, server) = _service();
    server.reply(500);

    await expectLater(service.refreshSettings(), throwsA(isA<ApiException>()));
  });

  test('a save sends the key once and keeps the settings it returns', () async {
    final (service, server) = _service();
    server.reply(200, {
      'saved': true,
      'checks': aiPassed.toJson(),
      'settings': aiConfigured().toJson(),
    });

    final result = await service.save(_connection, 'm');

    expect(result.saved, isTrue);
    expect(server.asked.single.method, 'PUT');
    expect(server.asked.single.receiveTimeout, AiSettingsService.testLimit);
    expect(server.bodies.single, {
      'service': 'bifrost',
      'baseUrl': 'https://bifrost.example.com/v1',
      'key': _key,
      'model': 'm',
    });
    expect(service.settings.value?.keyHint, 'abcd');
  });

  test('an unchanged key and headers are left out of the body', () async {
    final (service, server) = _service();
    server.reply(200, {
      'models': [
        {'id': 'a', 'name': 'A'},
      ],
    });

    final models = await service.models(
      const AiConnection(service: 'custom', baseUrl: 'https://x.test'),
    );

    expect(models.single.id, 'a');
    expect(server.bodies.single, {
      'service': 'custom',
      'baseUrl': 'https://x.test',
    });
    expect(server.asked.single.receiveTimeout, AiSettingsService.testLimit);
  });

  test('ChatGPT sends no address, key or headers', () async {
    final (service, server) = _service();
    server.reply(200, {'models': <Object>[]});

    await service.models(
      const AiConnection(
        service: chatGptServiceId,
        baseUrl: 'https://x.test',
        key: _key,
        headers: {'X-Foo': 'y'},
      ),
    );

    expect(server.bodies.single, {'service': 'chatgpt'});
  });

  test('a switch sends only what changed, within the usual limit', () async {
    final (service, server) = _service();
    server.reply(200, aiConfigured(briefs: false).toJson());

    await service.setSwitches(briefs: false);

    expect(server.asked.single.method, 'PATCH');
    expect(server.bodies.single, {'briefs': false});
    expect(server.asked.single.receiveTimeout, const Duration(seconds: 30));
    expect(service.settings.value?.briefs, isFalse);
  });

  test('removing leaves the choices and nothing of the old service', () async {
    final (service, server) = _service();
    service.settings.value = aiChatGpt();
    server.reply(204);

    await service.remove();

    final left = service.settings.value!;
    expect(left.configured, isFalse);
    expect(left.service, isNull);
    expect(left.chatgpt.signedIn, isFalse);
    expect(left.services, aiServices);
  });

  test('a refused removal keeps the settings', () async {
    final (service, server) = _service();
    service.settings.value = aiConfigured();
    server.reply(500);

    await expectLater(service.remove(), throwsA(isA<ApiException>()));
    expect(service.settings.value?.configured, isTrue);
  });

  test('a read that started before a write does not undo it', () async {
    final (service, server) = _service();
    service.settings.value = aiConfigured();
    final slow = Completer<(int, Object?)>();
    server.replies.add(() => slow.future);
    server.reply(204);

    final read = service.refreshSettings();
    await pumpEventQueue();
    await service.remove();
    slow.complete((200, aiConfigured().toJson()));

    expect((await read).configured, isFalse);
    expect(service.settings.value?.configured, isFalse);
  });

  test('the ChatGPT sign-in opens, finishes and signs out', () async {
    final (service, server) = _service();
    service.settings.value = aiUnset;
    server
      ..reply(200, {
        'attemptId': 'a1',
        'authorizeUrl': 'https://auth.openai.com/x',
        'redirectPath': '/auth/callback',
      })
      ..reply(200, {'email': 'me@example.com'})
      ..reply(204);

    final start = await service.startChatGpt(1455);
    expect(start.attemptId, 'a1');
    expect(server.bodies[0], {'port': 1455});

    expect(
      await service.finishChatGpt('a1', 'code=c&state=s'),
      'me@example.com',
    );
    expect(server.bodies[1], {'attemptId': 'a1', 'query': 'code=c&state=s'});
    expect(service.settings.value?.chatgpt.signedIn, isTrue);

    await service.signOutChatGpt();
    expect(service.settings.value?.chatgpt.signedIn, isFalse);
  });

  test('no log holds the key or the sign-in code, also on failure', () async {
    final seen = <TalkerData>[];
    final logs = AppLogger.instance.talker.stream.listen(seen.add);
    addTearDown(logs.cancel);
    final (service, server) = _service();
    server
      ..reply(422, _error('ai_key_rejected'))
      ..reply(422, _error('ai_key_rejected'))
      ..replies.add(() => throw StateError('socket'))
      ..reply(422, _error('ai_sign_in_needed'))
      ..reply(200, aiUnset.toJson());

    await expectLater(service.save(_connection, 'm'), throwsA(anything));
    await expectLater(service.models(_connection), throwsA(anything));
    await expectLater(service.models(_connection), throwsA(anything));
    await expectLater(
      service.finishChatGpt('a1', 'code=$_key'),
      throwsA(anything),
    );
    // A call without a secret is still logged.
    await service.refreshSettings();
    await pumpEventQueue();

    expect(seen, isNotEmpty);
    for (final log in seen) {
      expect(log.generateTextMessage(), isNot(contains('SENTINEL')));
      expect(log.generateTextMessage(), isNot(contains('/api/ai/models')));
    }
  });
}
