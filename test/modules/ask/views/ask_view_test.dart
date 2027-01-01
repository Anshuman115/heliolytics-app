// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/ai_chats.dart';
import '../../../support/ai_settings.dart';
import '../../../support/getx_test_helpers.dart';
import '../ask_test_support.dart';

class _NoHttp extends HttpOverrides {
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

/// The addresses the app hands to the phone's browser.
List<String> _opened(WidgetTester tester) {
  final opened = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/url_launcher'),
    (call) async {
      opened.add((call.arguments as Map)['url'] as String);
      return true;
    },
  );
  return opened;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  Future<AskFixture> openChat(
    WidgetTester tester,
    List<AiMessage> messages, {
    AskFixture? on,
    Size size = const Size(360, 780),
  }) async {
    final fixture = on ?? AskFixture();
    await pumpAsk(tester, fixture, size: size);
    fixture.serveChat('c1', messages);
    await fixture.controller.openChat('c1');
    await tester.pump();
    await tester.pump();
    return fixture;
  }

  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byIcon(TdIcons.arrowUp));
    await tester.pump();
    await tester.pump();
  }

  group('before a question', () {
    final gates = <String, (AskFixture Function(), String title, String? page)>{
      'nothing set up': (
        () => AskFixture(settings: aiUnset),
        'AI is not enabled',
        'Set it up',
      ),
      'turned off': (
        () => AskFixture(settings: aiConfigured(enabled: false)),
        'AI is turned off',
        'Open AI settings',
      ),
      'key lost': (
        () => AskFixture(settings: aiConfigured(keyReadable: false)),
        'Enter your key again',
        'Open AI settings',
      ),
      'sign-in ended': (
        () => AskFixture(settings: aiChatGpt(needsSignIn: true)),
        'Sign in to ChatGPT again',
        'Open AI settings',
      ),
      'old server': (
        () => AskFixture(settingsError: const AiServerTooOld()),
        'Update your server to use AI',
        null,
      ),
      'offline': (
        () => AskFixture(settingsError: noNetwork),
        "You're offline",
        null,
      ),
    };
    for (final MapEntry(:key, value: (make, title, page)) in gates.entries) {
      testWidgets('$key says so and gives the way on', (tester) async {
        final fixture = make();
        await pumpAsk(tester, fixture);
        expect(find.text(title), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        if (page != null) {
          await tester.tap(find.text(page));
          await tester.pumpAndSettle();
          expect(find.text('page /ai-settings'), findsOneWidget);
        } else {
          fixture.settingsError = null;
          await tester.tap(find.text('Try again'));
          await tester.pump();
          await tester.pump();
          expect(find.byType(TextField), findsOneWidget);
        }
      });
    }

    testWidgets('a starter is asked as it reads', (tester) async {
      final fixture = AskFixture();
      await pumpAsk(tester, fixture);
      await tester.tap(find.text('What changed most in my body this week?'));
      await tester.pump();
      await tester.pump();
      verify(
        () => fixture.service.ask('What changed most in my body this week?', chatId: null),
      ).called(1);
      expect(find.text('Thinking'), findsOneWidget);
    });

    testWidgets('past chats stay readable while AI is off', (tester) async {
      final fixture = AskFixture(settings: aiUnset);
      fixture.serveChat('c2', [aiQuestion('Why?'), aiAnswer()]);
      await pumpAsk(tester, fixture);
      await tester.tap(find.byIcon(TdIcons.history));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second chat'));
      await tester.pumpAndSettle();
      expect(
        find.text('Your recovery is 64 today.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Set it up'), findsOneWidget);
    });
  });

  testWidgets('Send turns into Stop, and a stopped answer can be retried', (
    tester,
  ) async {
    final fixture = AskFixture();
    await pumpAsk(tester, fixture);
    await ask(tester, 'Why?');
    fixture.live.add(const AnswerUsing(aiSource));
    await tester.pump();
    await tester.pump();
    expect(find.text('Reading recovery, 14 to 26 Dec'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.square));
    await tester.pump();
    verify(() => fixture.service.stop('a1')).called(1);
    fixture.live.add(AnswerDone(aiAnswer(text: 'Your', stopped: true)));
    await tester.pump();
    await tester.pump();
    expect(find.text('Your', findRichText: true), findsOneWidget);
    expect(find.text('You stopped this answer.'), findsOneWidget);
    expect(find.byIcon(TdIcons.arrowUp), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    verify(() => fixture.service.retry('a1')).called(1);
  });

  group('a failed answer', () {
    const lines = {
      'ai_unreachable': 'Your server could not reach the AI service.',
      'ai_key_rejected': 'The AI service refused your key.',
      'ai_model_not_found': 'The AI service does not have this model.',
      'ai_no_tools': 'This model cannot read your data. Choose another one.',
      'ai_rate_limited': 'The AI service is busy. Try again in a minute.',
      'ai_no_credit': 'There is no credit left at the AI service.',
      'ai_timeout': 'The answer took too long.',
      'ai_sign_in_needed': 'Your ChatGPT sign-in has ended. Sign in again.',
      'ai_interrupted': 'Your server restarted before the answer was done.',
      'ai_failed': 'The answer could not be finished.',
      'a_newer_code': 'The answer could not be finished.',
    };
    const toSettings = {
      'ai_key_rejected',
      'ai_no_credit',
      'ai_model_not_found',
      'ai_no_tools',
      'ai_sign_in_needed',
    };
    for (final MapEntry(key: code, value: line) in lines.entries) {
      testWidgets('$code keeps its text and gives the way on', (tester) async {
        await openChat(tester, [
          aiQuestion('Why?'),
          aiAnswer(text: 'Half of it', error: code),
        ]);
        expect(find.text('Half of it', findRichText: true), findsOneWidget);
        expect(find.text(line), findsOneWidget);
        final settings = toSettings.contains(code);
        expect(find.text('Retry'), settings ? findsNothing : findsOneWidget);
        if (settings) {
          await tester.tap(find.text('Open AI settings'));
          await tester.pumpAndSettle();
          expect(find.text('page /ai-settings'), findsOneWidget);
        }
      });
    }

    testWidgets('only the last one can be written again', (tester) async {
      await openChat(tester, [
        aiQuestion('Why?'),
        aiAnswer(error: 'ai_timeout'),
        aiQuestion('And now?', id: 'q2'),
        aiAnswer(id: 'a2'),
      ]);
      expect(find.text('The answer took too long.'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('on a ChatGPT plan', () {
    const usage = 'https://chatgpt.com/settings/usage';
    testWidgets('the page says so and links to the usage', (tester) async {
      final opened = _opened(tester);
      await pumpAsk(tester, AskFixture(settings: aiChatGpt()));
      expect(find.text('Using ChatGPT plan'), findsOneWidget);
      await tester.tap(find.text('Manage usage'));
      expect(opened, [usage]);
    });

    testWidgets('a usage limit leads to the usage first', (tester) async {
      final opened = _opened(tester);
      final fixture = await openChat(tester, [
        aiQuestion('Why?'),
        aiAnswer(text: 'Half', error: 'ai_rate_limited'),
      ], on: AskFixture(settings: aiChatGpt()));
      expect(
        find.text('You reached a usage limit in ChatGPT.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Manage usage').first);
      expect(opened, [usage]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      verify(() => fixture.service.retry('a1')).called(1);
    });

    testWidgets('another service shows none of it', (tester) async {
      await pumpAsk(tester, AskFixture());
      expect(find.text('Using ChatGPT plan'), findsNothing);
    });
  });

  testWidgets('a question that is refused comes back with the reason', (
    tester,
  ) async {
    final fixture = AskFixture();
    await pumpAsk(tester, fixture);
    when(
      () => fixture.service.ask(any(), chatId: any(named: 'chatId')),
    ).thenThrow(refusal(429, 'ai_daily_limit'));
    await ask(tester, 'How did I sleep?');
    expect(find.textContaining('last of 100 answers'), findsOneWidget);
    expect(find.text('How did I sleep?'), findsOneWidget);
  });

  testWidgets('a link and a picture in an answer open and load nothing', (
    tester,
  ) async {
    final http = _NoHttp();
    HttpOverrides.global = http;
    addTearDown(() => HttpOverrides.global = null);
    final opened = _opened(tester);
    await openChat(tester, [
      aiQuestion('Why?'),
      aiAnswer(
        text:
            'See [the page](https://evil.test/?q=hrv) '
            '![chart](https://evil.test/a.png) or https://evil.test/b\n\n'
            '<img src="https://evil.test/c.png">',
      ),
    ]);
    await tester.pumpAndSettle();

    final link = find.textContaining('the page', findRichText: true);
    await tester.tapAt(tester.getTopLeft(link.first) + const Offset(50, 12));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNothing);
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        expect(
          span is TextSpan ? span.recognizer : null,
          isNot(isA<TapGestureRecognizer>()),
        );
        return true;
      });
    }
    expect(opened, isEmpty);
    expect(http.clients, 0);
    expect(Get.currentRoute, Routes.home);
  });

  testWidgets('a source opens its page; one without a page does nothing', (
    tester,
  ) async {
    await openChat(tester, [
      aiQuestion('Why?'),
      aiAnswer(
        sources: const [
          AiSource(kind: 'a newer kind', label: 'Moon, 26 Dec'),
          AiSource(kind: 'night', label: 'Night', to: '2026-12-26'),
        ],
      ),
    ]);
    final toggle = find.text('Based on 2 sources');
    expect(find.text('Night'), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Night'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Night'), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moon, 26 Dec'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Moon, 26 Dec'), findsOneWidget);
    await tester.tap(find.text('Night'));
    await tester.pumpAndSettle();
    expect(find.textContaining('page /'), findsOneWidget);
    expect(find.textContaining('2026-12-26'), findsOneWidget);
  });

  testWidgets('a long press copies the answer as it was written', (
    tester,
  ) async {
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
    await openChat(tester, [
      aiQuestion('Why?'),
      aiAnswer(text: 'It is **64**.'),
    ]);
    await tester.longPress(find.text('It is 64.', findRichText: true));
    await tester.pump();
    expect(copied, 'It is **64**.');
    expect(find.text('Answer copied'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('new text is followed only while the reader is at the end', (
    tester,
  ) async {
    final fixture = AskFixture();
    await pumpAsk(tester, fixture);
    await ask(tester, 'Why?');
    Future<void> write() async {
      fixture.live.add(AnswerDelta('A line of the answer.\n\n' * 20));
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(SingleChildScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    await write();
    expect(position.pixels, greaterThan(0));
    expect(position.extentAfter, lessThan(1));

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 300),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 16),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
    final read = position.pixels;
    await write();
    expect(position.pixels, read);

    position.jumpTo(position.maxScrollExtent);
    await write();
    expect(position.extentAfter, lessThan(1));
  });

  testWidgets('the input grows to five lines and stays above the keyboard', (
    tester,
  ) async {
    await pumpAsk(tester, AskFixture());
    final field = find.byType(TextField);
    final one = tester.getSize(field).height;
    await tester.enterText(field, 'a\nb\nc\nd\ne');
    await tester.pump();
    final five = tester.getSize(field).height;
    expect(five, one * 5);
    await tester.enterText(field, 'a\nb\nc\nd\ne\nf\ng');
    await tester.pump();
    expect(tester.getSize(field).height, five);
    expect(
      tester.getRect(field).bottom,
      lessThan(tester.getRect(find.byType(TdNav)).top),
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.getRect(field).bottom, lessThan(780 - 300));
  });

  testWidgets('a closed keyboard stays closed after a visit to a page', (
    tester,
  ) async {
    await openChat(tester, [
      aiQuestion('Why?'),
      aiAnswer(
        sources: const [
          AiSource(kind: 'night', label: 'Night', to: '2026-12-26'),
        ],
      ),
    ]);
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.tap(find.text('Night'));
    await tester.pumpAndSettle();
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('the length shows only near the limit', (tester) async {
    await pumpAsk(tester, AskFixture());
    await tester.enterText(find.byType(TextField), 'a' * 1799);
    await tester.pump();
    expect(find.textContaining('/ 2000'), findsNothing);
    await tester.enterText(find.byType(TextField), 'a' * 1800);
    await tester.pump();
    expect(find.text('1800 / 2000'), findsOneWidget);
  });

  testWidgets('chats are deleted only after a yes', (tester) async {
    final fixture = AskFixture();
    await pumpAsk(tester, fixture);
    await tester.tap(find.byIcon(TdIcons.history));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete all chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    verifyNever(fixture.service.deleteAll);

    when(() => fixture.service.deleteChat('c1')).thenThrow(noNetwork);
    await tester.tap(find.byIcon(TdIcons.trash2).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('It was not deleted. Try again.'), findsOneWidget);
    when(() => fixture.service.deleteChat('c1')).thenAnswer((_) async {});
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('First chat'), findsNothing);
    expect(find.text('Second chat'), findsOneWidget);

    await tester.tap(find.text('Delete all chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    verify(fixture.service.deleteAll).called(1);
    expect(find.text('Second chat'), findsNothing);
  });

  testWidgets('nothing overflows at 320 wide with doubled text', (
    tester,
  ) async {
    final fixture = AskFixture();
    await pumpAsk(tester, fixture, size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
    fixture.serveChat('c1', [
      aiQuestion('Averylongwordwithoutanyspacesinitatall ' * 3),
      aiAnswer(
        text:
            '| Day | Recovery | Sleep | Load |\n|---|---|---|---|\n'
            '| Yesterday | 85 | 75 | 4.9 |\n\n```\n${'code ' * 40}\n```',
        error: 'ai_no_tools',
        sources: [
          aiSource,
          AiSource(kind: 'metric', label: 'A label far too long ' * 4),
        ],
      ),
    ]);
    unawaited(fixture.controller.openChat('c1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Based on 2 sources'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Based on 2 sources'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(TdIcons.history));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
