// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_view.dart';

import '../../support/ai_settings.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockAi extends Mock
    with _ServiceLifecycle
    implements AiSettingsService {}

class _MockChatGpt extends Mock
    with _ServiceLifecycle
    implements ChatGptSignInService {}

ApiException aiFailure(String? code) => ApiException(
  type: ApiFailureType.clientError,
  path: AiSettingsService.path,
  statusCode: 422,
  code: code,
);

/// Checks that stop at the line [passed] with [code].
AiChecks aiStopped(int passed, String code) => AiChecks(
  connected: passed > 0,
  model: passed > 1,
  streams: passed > 2,
  tools: false,
  millis: 90,
  code: code,
);

/// The page over services the test steers.
class AiPage {
  AiPage(AiSettings? first) {
    registerFallbackValue(const AiConnection(service: 'bifrost'));
    when(() => ai.settings).thenReturn(settings);
    when(() => ai.refreshSettings()).thenAnswer(
      (_) async => first == null
          ? await Completer<AiSettings>().future
          : settings.value = first,
    );
    when(() => chatGpt.step).thenReturn(step);
    when(() => chatGpt.takeInterrupted()).thenAnswer((_) => interrupted);
    when(() => chatGpt.welcomed).thenAnswer((_) => welcomed);
    when(() => chatGpt.markWelcomed()).thenAnswer((_) async {
      welcomed = true;
    });
    when(() => chatGpt.signIn()).thenAnswer((_) async {
      settings.value = settings.value!.withChatGpt(aiChatGpt().chatgpt);
      return true;
    });
  }

  final ai = _MockAi();
  final chatGpt = _MockChatGpt();
  final connectivity = ConnectivityState();
  final settings = Rxn<AiSettings>();
  final step = ChatGptStep.idle.obs;
  bool interrupted = false;
  bool welcomed = true;

  late final AiSettingsController controller;

  void failReads(Object error) =>
      when(() => ai.refreshSettings()).thenThrow(error);

  /// The next save answers [checks] and keeps [after].
  void answerSave(AiChecks checks, AiSettings after) =>
      when(() => ai.save(any(), any())).thenAnswer((_) async {
        settings.value = after;
        return AiSaveResult(
          saved: checks.passed,
          checks: checks,
          settings: after,
        );
      });

  Future<void> pump(
    WidgetTester tester, {
    TdMode mode = TdMode.light,
    Size size = const Size(412, 900),
    double textScale = 1,
    Key? boundary,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    controller = Get.put(
      AiSettingsController(
        ai: ai,
        chatGpt: chatGpt,
        connectivity: connectivity,
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: tdTheme(mode, TdDayState.on),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: const AiSettingsView(),
        ),
      ),
    );
    await tester.pump();
  }
}

/// One state of the page: its services, and what is done after it opened.
typedef AiPageCase = (
  AiPage Function(),
  Future<void> Function(WidgetTester, AiPage)?,
);

void _fill(AiPage page) => page.controller
  ..setAddress('https://bifrost.example.com/v1')
  ..setKey('sk-typed')
  ..setModel('deepseek/deepseek-v4.1-flash');

AiPageCase _failedSave(int passed, String code) => (
  () => AiPage(aiUnset)..answerSave(aiStopped(passed, code), aiUnset),
  (tester, page) async {
    _fill(page);
    await page.controller.save();
  },
);

final AiSettings _planReady = aiUnset.withChatGpt(aiChatGpt().chatgpt);

/// Every state the page can show.
final Map<String, AiPageCase> aiPageCases = {
  'loading': (() => AiPage(null), null),
  'too-old': (() => AiPage(null)..failReads(const AiServerTooOld()), null),
  'load-failed': (() => AiPage(null)..failReads(aiFailure(null)), null),
  'saved-copy': (
    () => AiPage(null)
      ..settings.value = aiConfigured()
      ..failReads(aiFailure(null)),
    null,
  ),
  'unset': (() => AiPage(aiUnset), null),
  'unset-openrouter': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller.pickService('openrouter'),
  ),
  'bad-address': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller.setAddress('http://ai.example.com'),
  ),
  'own-machine': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller
      ..pickService('ollama')
      ..setAddress('http://192.168.1.20:11434/v1')
      ..setModel('qwen3:8b'),
  ),
  'own-relay': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller
      ..setAddress('http://192.168.1.20:8080/v1')
      ..setKey('sk'),
  ),
  'testing': (
    () {
      final page = AiPage(aiUnset);
      when(
        () => page.ai.save(any(), any()),
      ).thenAnswer((_) => Completer<AiSaveResult>().future);
      return page;
    },
    (tester, page) async {
      _fill(page);
      unawaited(page.controller.save());
    },
  ),
  'failed-key': _failedSave(0, 'ai_key_rejected'),
  'failed-tools': _failedSave(3, 'ai_no_tools'),
  'headers': (
    () => AiPage(aiConfigured(service: 'custom', headerNames: ['X-Team'])),
    (tester, page) async {
      page.controller
        ..change()
        ..advancedOpen.value = true;
    },
  ),
  'headers-edited': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller
      ..pickService('custom')
      ..advancedOpen.value = true
      ..addHeader(),
  ),
  'change': (
    () => AiPage(aiConfigured()),
    (tester, page) async => page.controller.change(),
  ),
  'key-unreadable': (
    () => AiPage(aiConfigured(keyReadable: false, configured: false)),
    null,
  ),
  'set-up': (() => AiPage(aiConfigured()), null),
  'set-up-off': (() => AiPage(aiConfigured(enabled: false)), null),
  'set-up-tested': (
    () {
      final page = AiPage(aiConfigured());
      when(() => page.ai.test()).thenAnswer((_) async => aiPassed);
      return page;
    },
    (tester, page) => page.controller.test(),
  ),
  'remove': (
    () => AiPage(aiConfigured()),
    (tester, page) async {
      await tester.ensureVisible(find.text('Remove'));
      await tester.pump();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
    },
  ),
  'models': (
    () {
      final page = AiPage(aiConfigured());
      when(() => page.ai.models(any())).thenAnswer(
        (_) async => const [
          AiModel(
            id: 'deepseek/deepseek-v4.1-flash',
            name: 'DeepSeek V4.1 Flash',
          ),
          AiModel(
            id: 'deepseek/deepseek-v4.1-pro-with-a-very-long-name-preview',
            name: 'deepseek/deepseek-v4.1-pro-with-a-very-long-name-preview',
          ),
          AiModel(id: 'qwen/qwen3-max', name: 'Qwen3 Max'),
        ],
      );
      return page;
    },
    (tester, page) async {
      page.controller.change();
      await tester.pump();
      await tester.ensureVisible(find.text('Load models'));
      await tester.pump();
      await tester.tap(find.text('Load models'));
      await tester.pumpAndSettle();
    },
  ),
  'chatgpt': (
    () => AiPage(aiUnset),
    (tester, page) async => page.controller.pickService(chatGptServiceId),
  ),
  'chatgpt-waiting': (
    () => AiPage(aiUnset)..step.value = ChatGptStep.waiting,
    (tester, page) async => page.controller.pickService(chatGptServiceId),
  ),
  'chatgpt-denied': (
    () {
      final page = AiPage(aiUnset);
      when(
        () => page.chatGpt.signIn(),
      ).thenThrow(const ChatGptSignInException(ChatGptProblem.notSignedIn));
      return page;
    },
    (tester, page) async {
      page.controller.pickService(chatGptServiceId);
      await page.controller.signIn();
    },
  ),
  'chatgpt-opening': (
    () => AiPage(aiUnset)..step.value = ChatGptStep.starting,
    (tester, page) async => page.controller.pickService(chatGptServiceId),
  ),
  'chatgpt-finishing': (
    () => AiPage(aiUnset)..step.value = ChatGptStep.finishing,
    (tester, page) async => page.controller.pickService(chatGptServiceId),
  ),
  'chatgpt-waiting-over-saved': (
    () => AiPage(aiConfigured()),
    (tester, page) async {
      page.controller
        ..change()
        ..pickService(chatGptServiceId);
      page.step.value = ChatGptStep.waiting;
    },
  ),
  'chatgpt-interrupted': (() => AiPage(aiUnset)..interrupted = true, null),
  'chatgpt-first-sign-in': (
    () => AiPage(aiUnset)..welcomed = false,
    (tester, page) async {
      page.controller.pickService(chatGptServiceId);
      await tester.pump();
      await tester.ensureVisible(find.text('Continue with ChatGPT'));
      await tester.pump();
      await tester.tap(find.text('Continue with ChatGPT'));
      await tester.pumpAndSettle();
    },
  ),
  'chatgpt-signed-in': (
    () => AiPage(_planReady),
    (tester, page) async => page.controller.pickService(chatGptServiceId),
  ),
  'chatgpt-limited': (
    () =>
        AiPage(_planReady)
          ..answerSave(aiStopped(1, 'ai_rate_limited'), _planReady),
    (tester, page) async {
      page.controller
        ..pickService(chatGptServiceId)
        ..setModel('gpt-5.5');
      await page.controller.save();
    },
  ),
  'chatgpt-set-up': (() => AiPage(aiChatGpt(briefs: false)), null),
  'chatgpt-needs-sign-in': (() => AiPage(aiChatGpt(needsSignIn: true)), null),
};
