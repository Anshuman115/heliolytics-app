// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/ai_settings/views/chatgpt_card.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/ai_settings.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/readable_text.dart';
import '../ai_settings_test_support.dart';

Finder _button(String label) => find.widgetWithText(TdButton, label);

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is AiField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump();
}

/// Opens the page in one of its cases.
Future<AiPage> _show(
  WidgetTester tester,
  String name, {
  TdMode mode = TdMode.light,
  Size size = const Size(412, 900),
  double textScale = 1,
}) async {
  final (build, after) = aiPageCases[name]!;
  final page = build();
  await page.pump(tester, mode: mode, size: size, textScale: textScale);
  await after?.call(tester, page);
  await tester.pump();
  return page;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final name in aiPageCases.keys) {
    for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (360.0, 2.0)]) {
      testWidgets('$name fits $width at ${scale}x', (tester) async {
        await _show(
          tester,
          name,
          mode: TdMode.dark,
          size: Size(width, 900),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final name in [
    'unset',
    'set-up',
    'set-up-tested',
    'remove',
    'chatgpt',
  ]) {
    testWidgets('$name breaks no word in doubled text', (tester) async {
      await _show(tester, name, size: const Size(320, 900), textScale: 2);
      // A host or a model name has no better place to break.
      expect(
        brokenWords().where((word) => !word.contains(RegExp(r'\w[./]\w'))),
        isEmpty,
      );
    });
  }

  testWidgets('the host line follows the address as it is typed', (
    tester,
  ) async {
    await _show(tester, 'unset');
    expect(find.text(AiSettingsCopy.destinationUnknown), findsOneWidget);

    await tester.enterText(_field('Address'), 'https://ai.example.com/v1');
    await tester.pump();
    expect(
      find.text('Your health data will go to ai.example.com.'),
      findsOneWidget,
    );

    await tester.enterText(_field('Address'), 'https://other.example.org/v1');
    await tester.pump();
    expect(
      find.text('Your health data will go to other.example.org.'),
      findsOneWidget,
    );
  });

  testWidgets('a private address stays only when that machine answers', (
    tester,
  ) async {
    await _show(tester, 'own-machine');
    expect(
      find.text(
        'Your health data stays with your own machine at '
        '192.168.1.20:11434.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the form types, fails, keeps its values and then saves', (
    tester,
  ) async {
    final page = await _show(tester, 'unset');
    expect(find.text('AI is not enabled'), findsOneWidget);
    await tester.enterText(_field('Address'), 'https://bifrost.example.com/v1');
    await tester.enterText(_field('Key'), 'sk-typed');
    await tester.enterText(_field('Model'), 'm');
    await tester.pump();
    expect(tester.widget<TextField>(_field('Key')).obscureText, isTrue);

    page.answerSave(aiStopped(1, 'ai_model_not_found'), aiUnset);
    await _tap(tester, _button('Test and save'));
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.text('Not tried'), findsNWidgets(2));
    expect(find.text('The service does not have this model.'), findsOneWidget);
    expect(find.text('Nothing was saved.'), findsOneWidget);
    expect(find.text('sk-typed'), findsOneWidget);

    page.answerSave(aiPassed, aiConfigured());
    await _tap(tester, _button('Test and save'));
    expect(find.text('The test passed'), findsOneWidget);
    expect(find.text('sk-typed'), findsNothing);
    expect(_button('Test again'), findsOneWidget);
    final sent = verify(() => page.ai.save(captureAny(), 'm')).captured;
    expect((sent.last as AiConnection).key, 'sk-typed');
  });

  testWidgets('every failure code has its own sentence', (tester) async {
    const codes = [
      'ai_unreachable',
      'ai_key_rejected',
      'ai_model_not_found',
      'ai_no_tools',
      'ai_rate_limited',
      'ai_no_credit',
      'ai_timeout',
      'ai_sign_in_needed',
      'ai_interrupted',
      'ai_failed',
      'ai_bad_address',
      'ai_not_set_up',
    ];
    final page = await _show(tester, 'set-up');
    final seen = <String>{};
    for (final code in codes) {
      when(() => page.ai.test()).thenThrow(aiFailure(code));
      await _tap(tester, _button('Test again'));
      final sentence = AiSettingsCopy.problem(code)!;
      expect(find.text(sentence), findsOneWidget, reason: code);
      seen.add(sentence);
    }
    expect(seen, hasLength(codes.length));

    when(() => page.ai.test()).thenThrow(aiFailure('ai_new_code'));
    await _tap(tester, _button('Test again'));
    expect(find.text('The request was rejected (422).'), findsOneWidget);
  });

  testWidgets('a new address drops the saved key hint', (tester) async {
    await _show(tester, 'change');
    expect(find.text('Saved, ends in abcd'), findsOneWidget);

    await tester.enterText(_field('Address'), 'https://other.example.com');
    await tester.pump();

    expect(find.text('Saved, ends in abcd'), findsNothing);
    expect(tester.widget<TdButton>(_button('Test and save')).disabled, isTrue);
  });

  testWidgets('leaving the app hides a shown key', (tester) async {
    final page = await _show(tester, 'unset');
    await tester.enterText(_field('Key'), 'sk-typed');
    await _tap(tester, find.text('Show'));
    expect(tester.widget<TextField>(_field('Key')).obscureText, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(tester.widget<TextField>(_field('Key')).obscureText, isTrue);
    expect(page.controller.key.value, 'sk-typed');
  });

  testWidgets('a model is picked from the loaded ones', (tester) async {
    final page = await _show(tester, 'models');
    await tester.enterText(find.byType(TextField).last, 'max QWEN');
    await tester.pump();
    expect(find.text('DeepSeek V4.1 Flash'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'zzz');
    await tester.pump();
    expect(find.text('No model matches.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'qwen');
    await tester.pump();
    await tester.tap(find.text('Qwen3 Max'));
    await tester.pumpAndSettle();
    expect(page.controller.model.value, 'qwen/qwen3-max');
    expect(find.text('qwen/qwen3-max'), findsOneWidget);
  });

  testWidgets('remove asks first', (tester) async {
    final page = await _show(tester, 'remove');
    when(() => page.ai.remove()).thenAnswer((_) async {
      page.settings.value = aiUnset;
    });
    expect(find.text(AiSettingsCopy.removeBody), findsOneWidget);
    // The lit button is the one that loses nothing.
    expect(tester.widget<TdButton>(_button('Keep')).kind, ButtonKind.primary);
    expect(
      tester.widget<TdButton>(_button('Remove').last).kind,
      ButtonKind.secondary,
    );
    await tester.tap(_button('Keep'));
    await tester.pumpAndSettle();
    verifyNever(() => page.ai.remove());

    await _tap(tester, _button('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Remove').last);
    await tester.pumpAndSettle();
    verify(() => page.ai.remove()).called(1);
    expect(find.text('AI is not enabled'), findsOneWidget);
  });

  testWidgets('an unreadable key says why and can still be removed', (
    tester,
  ) async {
    await _show(tester, 'key-unreadable');
    expect(find.text(AiSettingsCopy.unreadableBody), findsOneWidget);
    expect(_button('Remove'), findsOneWidget);
    expect(find.text('Saved, ends in abcd'), findsNothing);
  });

  testWidgets('the first ChatGPT sign-in explains the plan, once', (
    tester,
  ) async {
    await _show(tester, 'chatgpt-first-sign-in');
    expect(find.text(AiSettingsCopy.welcomeTitle), findsOneWidget);
    await tester.tap(_button('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text('Using ChatGPT plan'), findsOneWidget);

    // Opened again, the page says nothing more.
    final page = AiPage(aiChatGpt());
    resetGetx();
    await tester.pumpWidget(const SizedBox());
    await page.pump(tester);
    await tester.pumpAndSettle();
    expect(find.text(AiSettingsCopy.welcomeTitle), findsNothing);
  });

  testWidgets('the plan is explained on return when the page was left', (
    tester,
  ) async {
    final page = AiPage(aiUnset.withChatGpt(aiChatGpt().chatgpt))
      ..welcomed = false;
    await page.pump(tester);
    await tester.pumpAndSettle();

    expect(find.text(AiSettingsCopy.welcomeTitle), findsOneWidget);
    expect(page.welcomed, isTrue);
    await tester.tap(_button('Got it'));
    await tester.pumpAndSettle();
    // The set-up goes on where it was left.
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text('Using ChatGPT plan'), findsOneWidget);
  });

  testWidgets('a renewed sign-in on the saved page explains the plan too', (
    tester,
  ) async {
    final page = AiPage(aiChatGpt(needsSignIn: true))..welcomed = false;
    await page.pump(tester);
    await _tap(tester, find.byType(ChatGptButton));
    await tester.pumpAndSettle();
    expect(find.text(AiSettingsCopy.welcomeTitle), findsOneWidget);
  });

  testWidgets('a denied sign-in offers the button again', (tester) async {
    await _show(tester, 'chatgpt-denied');
    expect(find.text('Not signed in. You can try again.'), findsOneWidget);
    expect(
      tester.widget<ChatGptButton>(find.byType(ChatGptButton)).onPressed,
      isNotNull,
    );
    expect(_button('Test and save'), findsOneWidget);
    expect(tester.widget<TdButton>(_button('Test and save')).disabled, isTrue);
  });

  testWidgets('a running sign-in shows one Cancel, then the form has its own', (
    tester,
  ) async {
    final page = await _show(tester, 'chatgpt-waiting-over-saved');
    clearInteractions(page.chatGpt);
    when(page.chatGpt.cancel).thenAnswer((_) {
      page.step.value = ChatGptStep.idle;
    });
    expect(_button('Cancel'), findsOneWidget);
    await _tap(tester, _button('Cancel'));
    verify(page.chatGpt.cancel).called(1);
    expect(find.byType(ChatGptButton), findsOneWidget);
    expect(page.controller.changing.value, isTrue);

    expect(_button('Cancel'), findsOneWidget);
    await _tap(tester, _button('Cancel'));
    expect(page.controller.changing.value, isFalse);
    expect(_button('Test again'), findsOneWidget);
  });

  testWidgets('an answer on its way to the server cannot be cancelled', (
    tester,
  ) async {
    await _show(tester, 'chatgpt-finishing');
    expect(find.text('Signing in'), findsOneWidget);
    expect(_button('Cancel'), findsNothing);
    expect(find.byType(ChatGptButton), findsNothing);
  });

  testWidgets('a sign-in Android cut off is offered again', (tester) async {
    for (final saved in [aiUnset, aiConfigured(), aiChatGpt(signedIn: false)]) {
      final page = AiPage(saved)..interrupted = true;
      await page.pump(tester);
      await tester.pump();
      expect(
        find.text(
          'Android stopped the app before the sign-in was done. Try again.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<ChatGptButton>(find.byType(ChatGptButton)).onPressed,
        isNotNull,
      );
      resetGetx();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a cut-off sign-in that worked just shows the account', (
    tester,
  ) async {
    final page = AiPage(aiUnset.withChatGpt(aiChatGpt().chatgpt))
      ..interrupted = true;
    await page.pump(tester);
    await tester.pump();
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.textContaining('Android stopped'), findsNothing);
  });

  testWidgets('the wait for the browser can be cancelled', (tester) async {
    final page = await _show(tester, 'chatgpt-waiting');
    clearInteractions(page.chatGpt);
    await _tap(tester, _button('Cancel'));
    verify(page.chatGpt.cancel).called(1);
  });

  testWidgets('a plan limit leads to the usage page', (tester) async {
    await _show(tester, 'chatgpt-limited');
    expect(find.text(AiSettingsCopy.planLimited), findsOneWidget);
    expect(_button('Manage usage'), findsOneWidget);
  });

  testWidgets('briefs on a ChatGPT plan wait for the switch', (tester) async {
    final page = await _show(tester, 'chatgpt-set-up');
    when(
      () => page.ai.setSwitches(briefs: true),
    ).thenAnswer((_) async => page.settings.value = aiChatGpt());
    expect(find.text(AiSettingsCopy.briefsPlanSub), findsOneWidget);
    final briefs = find.byType(TdToggle).last;
    expect(tester.widget<TdToggle>(briefs).value, isFalse);

    await _tap(tester, briefs);

    expect(tester.widget<TdToggle>(briefs).value, isTrue);
  });

  testWidgets('a sign-in that stopped working asks for a new one', (
    tester,
  ) async {
    final page = await _show(tester, 'chatgpt-needs-sign-in');
    expect(find.text(AiSettingsCopy.needsSignIn), findsOneWidget);
    expect(find.text('Last signed in as me@example.com'), findsOneWidget);
    expect(find.byType(ChatGptButton), findsOneWidget);
    expect(tester.widget<TdButton>(_button('Test again')).disabled, isTrue);

    // Another account is refused until this one is signed out.
    when(
      page.chatGpt.signIn,
    ).thenThrow(const ChatGptSignInException(ChatGptProblem.notSignedIn));
    await _tap(tester, find.byType(ChatGptButton));
    expect(
      find.text('Not signed in. Use the same account, or sign out first.'),
      findsOneWidget,
    );
    expect(find.text(AiSettingsCopy.signOutNote), findsOneWidget);
    when(page.ai.signOutChatGpt).thenAnswer((_) async {
      page.settings.value = page.settings.value!.withChatGpt(aiSignedOut);
    });
    await _tap(tester, _button('Sign out'));
    expect(find.text(AiSettingsCopy.planTitle), findsOneWidget);
    expect(find.textContaining('Not signed in'), findsNothing);
    expect(_button('Sign out'), findsNothing);
  });

  testWidgets('Back asks before typed values are lost', (tester) async {
    await _show(tester, 'unset');
    await tester.enterText(_field('Key'), 'sk-typed');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(TdDiscardScope.title), findsOneWidget);
  });

  testWidgets('the Claude command is copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await _show(tester, 'set-up');
    await _tap(tester, find.text('Copy'));
    await tester.pump();
    expect(copied, './heliolytics connect Claude');
    expect(find.text('Copied'), findsOneWidget);
  });
}
