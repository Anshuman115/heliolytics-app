import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';

import '../cloud_api_test_support.dart';

const String _newUrl = 'https://own.example';

void main() {
  late MockApiConfigStorage storage;
  late MockApiService api;
  late MockHealthDataRefreshCoordinator refresh;

  setUpAll(() {
    registerFallbackValue(
      ApiConfig.parse(cloudApiStoredUrl, cloudApiStoredKey),
    );
    registerFallbackValue(() async {});
  });

  setUp(() {
    storage = MockApiConfigStorage();
    api = MockApiService();
    refresh = MockHealthDataRefreshCoordinator();
    when(
      () => storage.read(apiBaseUrlStorageKey),
    ).thenAnswer((_) async => cloudApiStoredUrl);
    when(
      () => storage.read(apiKeyStorageKey),
    ).thenAnswer((_) async => cloudApiStoredKey);
    when(() => storage.save(any())).thenAnswer((_) async {});
    when(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).thenAnswer((invocation) async {
      await (invocation.namedArguments[#save] as Future<void> Function())();
    });
  });

  CloudApiController newController() =>
      CloudApiController(storage: storage, api: api, refresh: refresh);

  test('starts in the loading frame', () {
    expect(newController().state, CloudApiPageState.loading);
  });

  test('loads both stored values into the filled frame', () async {
    final controller = newController();

    await controller.load();

    expect(controller.state, CloudApiPageState.filled);
    expect(controller.loadStatus.value, LoadStatus.ready);
    expect(controller.url.value, cloudApiStoredUrl);
    expect(controller.apiKey.value, cloudApiStoredKey);
    expect(controller.parseIssue.value, isNull);
    expect(controller.testStatus.value, CloudApiTestStatus.notTested);
    expect(controller.saveStatus.value, CloudApiSaveStatus.idle);
  });

  test('a failed read shows the load failed frame', () async {
    when(() => storage.read(apiBaseUrlStorageKey)).thenThrow(Exception('disk'));
    final controller = newController();

    await controller.load();

    expect(controller.state, CloudApiPageState.loadFailed);
    expect(controller.loadStatus.value, LoadStatus.failed);
  });

  test('both bad values report the URL first', () async {
    final controller = newController();
    await controller.load();
    controller
      ..setUrl('api.heliolytics.app')
      ..setApiKey('phone.abc');

    await controller.save();

    expect(controller.state, CloudApiPageState.urlInvalid);
    expect(controller.parseIssue.value, CloudApiParseIssue.url);
    verifyNever(() => storage.save(any()));
    verifyNever(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    );
  });

  test('a bad key shows the key invalid frame and sends no probe', () async {
    final controller = newController();
    await controller.load();
    controller.setApiKey('web.${cloudApiStoredKey.split('.').last}');

    await controller.test();

    expect(controller.state, CloudApiPageState.keyInvalid);
    expect(controller.parseIssue.value, CloudApiParseIssue.key);
    verifyNever(() => api.probe(any()));
  });

  test('the probe shows testing then connected with its time', () async {
    final gate = Completer<Duration>();
    when(() => api.probe(any())).thenAnswer((_) => gate.future);
    final controller = newController();
    await controller.load();

    final tested = controller.test();
    expect(controller.state, CloudApiPageState.testing);
    expect(controller.testStatus.value, CloudApiTestStatus.testing);

    gate.complete(const Duration(milliseconds: 128));
    await tested;

    expect(controller.state, CloudApiPageState.testConnected);
    expect(controller.testStatus.value, CloudApiTestStatus.connected);
    expect(controller.latencyMs, 128);
  });

  test('testing the typed values never saves them', () async {
    final controller = newController();
    await controller.load();
    controller
      ..setUrl(_newUrl)
      ..setApiKey(cloudApiStoredKey);
    when(
      () => api.probe(any()),
    ).thenAnswer((_) async => const Duration(milliseconds: 128));

    await controller.test();

    final probed = verify(() => api.probe(captureAny())).captured.single;
    expect((probed as ApiConfig).baseUrl, _newUrl);
    expect(probed.apiKey, cloudApiStoredKey);
    verifyNever(() => storage.save(any()));
    verifyNever(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    );
  });

  test('a silent probe shows the test failed frame', () async {
    final controller = newController();
    await controller.load();
    when(() => api.probe(any())).thenThrow(Exception('offline'));

    await controller.test();

    expect(controller.state, CloudApiPageState.testFailed);
    expect(controller.testStatus.value, CloudApiTestStatus.failed);
    expect(controller.latencyMs, isNull);
  });

  test('saving unchanged values writes nothing and drops no caches', () async {
    final controller = newController();
    await controller.load();

    await controller.save();

    expect(controller.state, CloudApiPageState.saved);
    expect(controller.saveStatus.value, CloudApiSaveStatus.saved);
    verifyNever(() => storage.save(any()));
    verifyNever(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    );
  });

  test('saving changed values goes through the coordinator', () async {
    final controller = newController();
    await controller.load();
    controller.setUrl(_newUrl);

    await controller.save();

    expect(controller.state, CloudApiPageState.saved);
    verify(() => storage.save(any())).called(1);
    verify(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).called(1);
  });

  test('a slow save shows the saving frame first', () async {
    final gate = Completer<void>();
    when(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).thenAnswer((invocation) async {
      await gate.future;
      await (invocation.namedArguments[#save] as Future<void> Function())();
    });
    final controller = newController();
    await controller.load();
    controller.setUrl(_newUrl);

    final saved = controller.save();
    expect(controller.state, CloudApiPageState.saving);
    expect(controller.saveStatus.value, CloudApiSaveStatus.saving);

    gate.complete();
    await saved;

    expect(controller.state, CloudApiPageState.saved);
  });

  test('a connected probe stays through saving and saved', () async {
    when(
      () => api.probe(any()),
    ).thenAnswer((_) async => const Duration(milliseconds: 128));
    final controller = newController();
    await controller.load();
    await controller.test();
    final gate = Completer<String?>();
    when(() => storage.read(apiBaseUrlStorageKey)).thenAnswer((_) async {
      return gate.future;
    });

    final saved = controller.save();
    expect(controller.state, CloudApiPageState.saving);
    expect(controller.testStatus.value, CloudApiTestStatus.connected);
    expect(controller.latencyMs, 128);

    gate.complete(cloudApiStoredUrl);
    await saved;

    expect(controller.state, CloudApiPageState.saved);
    expect(controller.testStatus.value, CloudApiTestStatus.connected);
    expect(controller.latencyMs, 128);
  });

  test('editing the URL clears a shown test result', () async {
    when(
      () => api.probe(any()),
    ).thenAnswer((_) async => const Duration(milliseconds: 128));
    final controller = newController();
    await controller.load();
    await controller.test();
    expect(controller.state, CloudApiPageState.testConnected);

    controller.setUrl(_newUrl);

    expect(controller.testStatus.value, CloudApiTestStatus.notTested);
    expect(controller.latencyMs, isNull);
    expect(controller.state, CloudApiPageState.filled);
  });

  test('editing the key clears a shown test result', () async {
    when(
      () => api.probe(any()),
    ).thenAnswer((_) async => const Duration(milliseconds: 128));
    final controller = newController();
    await controller.load();
    await controller.test();

    controller.setApiKey('$cloudApiStoredKey ');

    expect(controller.testStatus.value, CloudApiTestStatus.notTested);
    expect(controller.latencyMs, isNull);
    expect(controller.state, CloudApiPageState.filled);
  });

  test('a failed save shows failed and keeps the form', () async {
    when(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).thenThrow(Exception('disk'));
    final controller = newController();
    await controller.load();
    controller.setUrl(_newUrl);

    await controller.save();

    expect(controller.saveStatus.value, CloudApiSaveStatus.failed);
    expect(controller.state, CloudApiPageState.filled);
    expect(controller.url.value, _newUrl);
  });

  test('editing after a failed save ends the failure', () async {
    when(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).thenThrow(Exception('disk'));
    final controller = newController();
    await controller.load();
    controller.setUrl(_newUrl);
    await controller.save();
    expect(controller.saveStatus.value, CloudApiSaveStatus.failed);

    controller.setApiKey(cloudApiStoredKey);

    expect(controller.saveStatus.value, CloudApiSaveStatus.idle);
  });

  test('editing during a probe drops the old answer', () async {
    final gate = Completer<Duration>();
    when(() => api.probe(any())).thenAnswer((_) => gate.future);
    final controller = newController();
    await controller.load();
    final probe = controller.test();
    expect(controller.state, CloudApiPageState.testing);

    controller.setApiKey('$cloudApiStoredKey ');
    gate.complete(const Duration(milliseconds: 128));
    await probe;

    expect(controller.testStatus.value, CloudApiTestStatus.notTested);
    expect(controller.latencyMs, isNull);
    expect(controller.state, CloudApiPageState.filled);
  });

  test('a test after a save shows the probe frames', () async {
    final controller = newController();
    await controller.load();
    await controller.save();
    expect(controller.state, CloudApiPageState.saved);
    when(
      () => api.probe(any()),
    ).thenAnswer((_) async => const Duration(milliseconds: 128));

    await controller.test();

    expect(controller.state, CloudApiPageState.testConnected);
    expect(controller.saveStatus.value, CloudApiSaveStatus.idle);
  });

  test('editing a value ends the saved frame', () async {
    final controller = newController();
    await controller.load();
    await controller.save();

    controller.setUrl(_newUrl);

    expect(controller.state, CloudApiPageState.filled);
    expect(controller.saveStatus.value, CloudApiSaveStatus.idle);
  });
}
