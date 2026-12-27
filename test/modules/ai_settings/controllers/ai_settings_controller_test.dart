import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';

import '../../../support/ai_settings.dart';
import '../../../support/haptics_support.dart';
import '../../../support/memory_settings.dart';
import '../../../support/test_server.dart';

const _key = 'sk-SENTINEL-KEY-abcd';
const _address = 'https://bifrost.example.com/v1';

const _refused = AiChecks(
  connected: false,
  model: false,
  streams: false,
  tools: false,
  millis: 90,
  code: 'ai_key_rejected',
);

Map<String, dynamic> _saved(
  AiSettings settings, {
  AiChecks checks = aiPassed,
}) => {
  'saved': checks.passed,
  'checks': checks.toJson(),
  'settings': settings.toJson(),
};

/// The page over a server that answers [first] to the first read.
Future<(AiSettingsController, AiTestServer)> _open(AiSettings first) async {
  final server = AiTestServer()..reply(200, first.toJson());
  final dio = Dio()
    ..httpClientAdapter = server
    ..interceptors.add(AppLogger.instance.httpLogInterceptor);
  final ai = AiSettingsService(testServer(), dio: dio);
  final controller = AiSettingsController(
    ai: ai,
    chatGpt: ChatGptSignInService(ai: ai, settings: testSettings),
    connectivity: ConnectivityState(),
  )..onInit();
  await pumpEventQueue();
  server.bodies.clear();
  return (controller, server);
}

void _type(AiSettingsController controller) => controller
  ..setAddress(_address)
  ..setKey(_key)
  ..setModel('m');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('nothing is saved while the form misses something', () async {
    final (page, _) = await _open(aiUnset);
    expect(page.state, AiPageState.form);
    expect(page.canSave, isFalse);

    page.setAddress(_address);
    page.setModel('m');
    expect(page.canSave, isFalse, reason: 'Bifrost needs a key');
    page.setKey(_key);
    expect(page.canSave, isTrue);
    page.setAddress('bifrost.example.com');
    expect(page.canSave, isFalse);
    expect(page.addressInvalid, isTrue);
  });

  test('a service that needs no key can be saved without one', () async {
    final (page, server) = await _open(aiUnset);
    page
      ..pickService('ollama')
      ..setAddress('http://192.168.1.4:11434/v1')
      ..setModel('qwen3');
    expect(page.canSave, isTrue);

    server.reply(200, _saved(aiConfigured(service: 'ollama', keyHint: null)));
    await page.save();

    expect(server.bodies.single, isNot(contains('key')));
    expect(page.state, AiPageState.setUp);
  });

  test('a failed test keeps the form; success clears the key', () async {
    final (page, server) = await _open(aiUnset);
    _type(page);

    server.reply(200, _saved(aiUnset, checks: _refused));
    await page.save();
    expect(page.state, AiPageState.form);
    expect(page.checks.value?.code, 'ai_key_rejected');
    expect(page.key.value, _key);
    expect(page.address.value, _address);
    expect(page.model.value, 'm');

    server.reply(200, _saved(aiConfigured()));
    await page.save();
    expect(page.state, AiPageState.setUp);
    expect(page.checks.value?.passed, isTrue);
    expect(page.key.value, isEmpty);
    page.change();
    expect(page.checks.value, isNull);
  });

  test('a request that fails keeps the form too', () async {
    final (page, server) = await _open(aiUnset);
    _type(page);
    server.reply(422, {
      'error': {'code': 'ai_bad_address', 'message': 'x'},
    });

    await page.save();

    expect(page.failure.value, isNotNull);
    expect(page.work.value, isNull);
    expect(page.key.value, _key);
    page.setAddress('$_address/');
    expect(page.failure.value, isNull);
  });

  test('a changed address or service drops the saved key', () async {
    final (page, server) = await _open(aiConfigured(headerNames: ['X-Team']));
    page.change();
    expect(page.storedKeyHint, 'abcd');
    expect(page.storedHeaders, ['X-Team']);
    expect(page.canSave, isTrue);

    page.setAddress('https://other.example.com/v1');
    expect(page.storedKeyHint, isNull);
    expect(page.storedHeaders, isEmpty);
    expect(page.canSave, isFalse);

    page.setAddress('$_address/');
    expect(page.storedKeyHint, 'abcd');

    page.pickService('custom');
    page.setAddress(_address);
    expect(page.storedKeyHint, isNull);
    expect(server.bodies, isEmpty);
  });

  test('headers go only when edited, and an edit replaces the set', () async {
    final saved = aiConfigured(service: 'custom', headerNames: ['X-Old']);
    final (page, server) = await _open(saved);
    page.change();
    server.reply(200, _saved(saved, checks: _refused));
    await page.save();
    expect(server.bodies.single, isNot(contains('headers')));

    page
      ..addHeader()
      ..setHeader(0, (name: ' X-New ', value: 'v'))
      ..addHeader();
    server.reply(200, _saved(saved, checks: _refused));
    await page.save();
    expect((server.bodies.last! as Map)['headers'], {'X-New': 'v'});

    page
      ..removeHeader(1)
      ..removeHeader(0);
    server.reply(200, _saved(saved, checks: _refused));
    await page.save();
    expect((server.bodies.last! as Map)['headers'], isEmpty);
  });

  test('the destination claims no more than the address proves', () async {
    final (page, _) = await _open(aiUnset);
    AiDestination at(String service, String address, [String model = 'm']) {
      page
        ..pickService(service)
        ..setAddress(address)
        ..setModel(model);
      return page.destination;
    }

    expect(at('bifrost', ''), AiDestination.unknown);
    expect(at('bifrost', 'http://ai.example.com'), AiDestination.unknown);
    expect(at('bifrost', _address), AiDestination.outside);
    expect(at('bifrost', 'http://10.0.0.2'), AiDestination.ownRelay);
    expect(at('ollama', 'http://10.0.0.2'), AiDestination.ownMachine);
    expect(at('ollama', 'https://ollama.example.com'), AiDestination.outside);
    expect(
      at('ollama', 'http://10.0.0.2', 'gpt-oss:120b-cloud'),
      AiDestination.ownRelay,
    );
    page.pickService(chatGptServiceId);
    expect(page.destination, AiDestination.outside);
    expect(page.host, 'api.openai.com');
  });

  test('only a changed service is felt', () async {
    final felt = recordHaptics();
    final (page, _) = await _open(aiUnset);
    page
      ..pickService('ollama')
      ..pickService('ollama');
    expect(felt, [selectionTick]);
  });

  test('an unreadable key opens the form without the saved key', () async {
    final (page, _) = await _open(
      aiConfigured(keyReadable: false, configured: false),
    );
    expect(page.state, AiPageState.form);
    expect(page.address.value, _address);
    expect(page.storedKeyHint, isNull);
    expect(page.canSave, isFalse);
  });

  test('models are read once and again after the address changed', () async {
    final (page, server) = await _open(aiConfigured());
    page.change();
    final reply = {
      'models': [
        {'id': 'a', 'name': 'A'},
      ],
    };
    server.reply(200, reply);
    expect(await page.loadModels(), isTrue);
    expect(await page.loadModels(), isTrue);
    expect(server.bodies, hasLength(1));

    page
      ..setAddress('https://other.example.com')
      ..setKey(_key);
    expect(page.models, isEmpty);
    server.reply(200, {'models': <Object>[]});
    expect(await page.loadModels(), isFalse);
    expect(page.noModels.value, isTrue);
  });

  test('a ChatGPT save needs an account and sends no key or address', () async {
    final (page, server) = await _open(aiUnset);
    page
      ..setKey(_key)
      ..pickService(chatGptServiceId)
      ..setModel('gpt-5.5');
    expect(page.key.value, isEmpty);
    expect(page.canSave, isFalse);

    final (signedIn, server2) = await _open(
      aiUnset.withChatGpt(aiChatGpt().chatgpt),
    );
    signedIn
      ..pickService(chatGptServiceId)
      ..setModel('gpt-5.5');
    server2.reply(200, _saved(aiChatGpt()));
    await signedIn.save();

    expect(server2.bodies.single, {'service': 'chatgpt', 'model': 'gpt-5.5'});
    expect(server.bodies, isEmpty);
  });

  test('a sign-in ChatGPT refuses brings the button back', () async {
    final ended = {
      'error': {'code': 'ai_sign_in_needed', 'message': 'x'},
    };
    final (page, server) = await _open(aiChatGpt());
    page.change();
    server.reply(422, ended);
    await page.loadModels();
    expect(page.chatGptReady, isFalse);
    expect(page.settings?.chatgpt.email, 'me@example.com');
    expect(page.model.value, 'gpt-5.5');

    final (saved, server2) = await _open(aiChatGpt());
    server2.reply(200, {
      'checks': const AiChecks(
        connected: false,
        model: false,
        streams: false,
        tools: false,
        millis: 1,
        code: 'ai_sign_in_needed',
      ).toJson(),
    });
    await saved.test();
    expect(saved.settings?.needsAttention, isTrue);
    expect(saved.checks.value?.code, 'ai_sign_in_needed');
  });

  test('remove goes back to an empty form', () async {
    final (page, server) = await _open(aiConfigured());
    server.reply(204);

    await page.remove();

    expect(page.state, AiPageState.form);
    expect(page.address.value, isEmpty);
    expect(page.model.value, isEmpty);
    expect(page.dirty, isFalse);
  });

  test('a failed switch keeps the saved value and says so', () async {
    final (page, server) = await _open(aiConfigured());
    server.reply(500);

    await page.setBriefs(false);

    expect(page.settings?.briefs, isTrue);
    expect(page.failure.value, isNotNull);
  });

  test('leaving clears the key, also when the test ends later', () async {
    final (page, server) = await _open(aiUnset);
    _type(page);
    final late = Completer<(int, Object?)>();
    server.replies.add(() => late.future);
    final saving = page.save();
    await pumpEventQueue();

    page.onDelete();
    expect(page.key.value, isEmpty);

    late.complete((200, _saved(aiUnset, checks: _refused)));
    await saving;
    expect(page.checks.value, isNull);
  });

  test('a read that ends late does not wipe what was typed', () async {
    final (page, server) = await _open(aiUnset);
    _type(page);
    server.reply(200, aiUnset.toJson());

    await page.load();

    expect(page.key.value, _key);
  });

  test('no log line of this page holds the key', () async {
    final seen = <TalkerData>[];
    final logs = AppLogger.instance.talker.stream.listen(seen.add);
    final (page, server) = await _open(aiUnset);
    _type(page);
    server.reply(422, {
      'error': {'code': 'ai_failed', 'message': 'echo $_key'},
    });
    await page.save();
    server.reply(200, 'broken $_key');
    await page.loadModels();
    server.replies.add(() => throw StateError('socket $_key'));
    await page.save();
    server.reply(200, _saved(aiConfigured()));
    await page.save();
    await pumpEventQueue();
    await logs.cancel();

    expect(seen, isNotEmpty);
    for (final entry in seen) {
      expect(entry.generateTextMessage(), isNot(contains('SENTINEL')));
      expect('${entry.exception} ${entry.error}', isNot(contains('SENTINEL')));
    }
  });
}
