import 'dart:async';
import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';

import '../../../support/ai_chats.dart';
import '../../../support/ai_settings.dart';
import '../../../support/getx_test_helpers.dart';
import '../ask_test_support.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<AskController> start(AskFixture fixture) async {
    final controller = Get.put(fixture.controller);
    await pumpEventQueue();
    return controller;
  }

  Future<void> ask(AskController controller, String text) async {
    controller.draft.value = text;
    await controller.send();
    await pumpEventQueue();
  }

  void leaveApp() {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
  }

  void returnToApp() {
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
  }

  tearDown(resetGetx);

  group('the starters', () {
    DayMetric day(ReadinessBand? band) =>
        DayMetric(dayKey: '2026-12-27', readinessBand: band);
    SleepScore night(SleepFactorRating rating) => SleepScore(
      dayKey: '2026-12-27',
      score: 60,
      factors: [SleepScoreFactor(key: 'asleep', rating: rating)],
    );
    ActivityMetric workout(DateTime end, {ActivityKind? kind}) =>
        ActivityMetric(
          kind: kind ?? ActivityKind.workout,
          dayKey: '2026-12-26',
          startedAt: end.subtract(const Duration(minutes: 30)),
          endedAt: end,
          durationSec: 1800,
          sportType: 1,
          sportName: 'Run',
          hasDetail: false,
        );

    test('without day data the ones for any day fill the page', () async {
      final fixture = AskFixture();
      when(
        () => fixture.daily.fetchDay(any()),
      ).thenAnswer((_) async => throw noNetwork);
      final controller = await start(fixture);
      final first = controller.starters.value!;
      expect(first.toSet(), {
        AskStarter.weekChange,
        AskStarter.bestDays,
        AskStarter.fitness,
        AskStarter.tonight,
      });
    });

    test('the day comes first and a new day turns the rest', () async {
      final fixture = AskFixture();
      when(
        () => fixture.daily.fetchDay('2026-12-27'),
      ).thenAnswer((_) async => day(ReadinessBand.low));
      when(
        () => fixture.sleep.fetchScore('2026-12-27'),
      ).thenAnswer((_) async => night(SleepFactorRating.holdingBackALittle));
      when(
        () => fixture.activities.fetchRange('2026-12-26', '2026-12-27'),
      ).thenAnswer(
        (_) async => [
          workout(fixture.now.subtract(const Duration(hours: 23))),
        ],
      );
      final controller = await start(fixture);
      expect(controller.starters.value, [
        AskStarter.lowRecovery,
        AskStarter.shortSleep,
        AskStarter.recentWorkout,
        AskStarter.tonight,
      ]);
    });

    test('a good day, enough sleep and no own workout', () async {
      final fixture = AskFixture();
      when(
        () => fixture.daily.fetchDay(any()),
      ).thenAnswer((_) async => day(ReadinessBand.good));
      when(
        () => fixture.sleep.fetchScore(any()),
      ).thenAnswer((_) async => night(SleepFactorRating.onTrack));
      when(() => fixture.activities.fetchRange(any(), any())).thenAnswer(
        (_) async => [
          workout(fixture.now.subtract(const Duration(hours: 25))),
          workout(fixture.now, kind: ActivityKind.auto),
        ],
      );
      final controller = await start(fixture);
      expect(controller.starters.value, [
        AskStarter.goodRecovery,
        AskStarter.tonight,
        AskStarter.weekChange,
        AskStarter.bestDays,
      ]);
    });

    test('a new chat and a return to the tab read the day again', () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      when(
        () => fixture.daily.fetchDay(any()),
      ).thenAnswer((_) async => day(ReadinessBand.good));
      controller.retryFailed();
      await pumpEventQueue();
      expect(controller.starters.value!.first, AskStarter.goodRecovery);
      when(
        () => fixture.daily.fetchDay(any()),
      ).thenAnswer((_) async => day(ReadinessBand.low));
      controller.newChat();
      await pumpEventQueue();
      expect(controller.starters.value!.first, AskStarter.lowRecovery);
    });

    testWidgets('a slow server does not hold the page', (tester) async {
      final fixture = AskFixture();
      when(
        () => fixture.daily.fetchDay(any()),
      ).thenAnswer((_) => Completer<DayMetric?>().future);
      final controller = Get.put(fixture.controller);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.starters.value, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.starters.value, hasLength(4));
    });
  });

  group('the gate', () {
    final cases = <String, (AskFixture Function(), AskGate)>{
      'a 404': (
        () => AskFixture(settingsError: const AiServerTooOld()),
        AskGate.serverTooOld,
      ),
      'no network and no copy': (
        () => AskFixture(settingsError: noNetwork),
        AskGate.offline,
      ),
      'a server error': (
        () => AskFixture(settingsError: refusal(500, 'internal')),
        AskGate.failed,
      ),
      'nothing set up': (
        () => AskFixture(settings: aiUnset),
        AskGate.notEnabled,
      ),
      'an unreadable key': (
        () => AskFixture(
          settings: aiConfigured(keyReadable: false, configured: false),
        ),
        AskGate.keyLost,
      ),
      'an ended ChatGPT sign-in': (
        () => AskFixture(settings: aiChatGpt(needsSignIn: true)),
        AskGate.signInAgain,
      ),
      'AI turned off': (
        () => AskFixture(settings: aiConfigured(enabled: false)),
        AskGate.turnedOff,
      ),
      'a set up service': (AskFixture.new, AskGate.ready),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      test('$key is ${value.$2.name}', () async {
        final fixture = value.$1();
        final controller = Get.put(fixture.controller);
        expect(controller.gate, AskGate.loading);
        await pumpEventQueue();
        expect(controller.gate, value.$2);
      });
    }

    test('a return to the tab reads failed settings again', () async {
      final fixture = AskFixture(settingsError: noNetwork);
      final controller = await start(fixture);
      fixture.settingsError = null;
      controller.retryFailed();
      await pumpEventQueue();
      expect(controller.gate, AskGate.ready);
    });

    test('a refusal because AI is off closes it and keeps the draft', () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      when(
        () => fixture.service.ask(any(), chatId: any(named: 'chatId')),
      ).thenThrow(refusal(409, 'ai_off'));
      fixture.settings = aiConfigured(enabled: false);

      await ask(controller, 'How did I sleep?');

      expect(controller.gate, AskGate.turnedOff);
      expect(controller.draft.value, 'How did I sleep?');
      expect(controller.blank, isTrue);
    });
  });

  test('an answer is read piece by piece, then kept', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);

    await ask(controller, '  Why is my recovery low? ');
    expect(controller.messages.single.text, 'Why is my recovery low?');
    expect(controller.busy, isTrue);
    expect(controller.draft.value, isEmpty);

    fixture.live
      ..add(AnswerSnapshot(aiAnswer(text: '', running: true)))
      ..add(const AnswerUsing(aiSource));
    await pumpEventQueue();
    expect(controller.reading.value, aiSource);

    fixture.live
      ..add(const AnswerDelta('Your sleep '))
      ..add(const AnswerDelta('was short.'));
    await pumpEventQueue();
    expect(controller.reading.value, isNull);
    expect(controller.live.value!.text, 'Your sleep was short.');

    fixture.live.add(
      AnswerDone(aiAnswer(text: 'Your sleep was short.', sources: [aiSource])),
    );
    await pumpEventQueue();
    expect(controller.busy, isFalse);
    expect(controller.messages.last.sources, [aiSource]);

    await ask(controller, 'And last week?');
    verify(() => fixture.service.ask('And last week?', chatId: 'c1')).called(1);
    expect(fixture.lives, hasLength(2));
  });

  test(
    'a snapshot replaces the text, so a new connection repeats none',
    () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      await ask(controller, 'Why?');
      fixture.live
        ..add(const AnswerDelta('Your sleep '))
        ..add(AnswerSnapshot(aiAnswer(text: 'Your sleep was', running: true)))
        ..add(const AnswerDelta(' short.'));
      await pumpEventQueue();
      expect(controller.live.value!.text, 'Your sleep was short.');
    },
  );

  test('the background stops the stream and the return catches up', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    await ask(controller, 'Why?');
    fixture.live.add(const AnswerDelta('Your'));
    await pumpEventQueue();

    leaveApp();
    await pumpEventQueue();
    expect(fixture.live.hasListener, isFalse);
    expect(controller.live.value!.text, 'Your');

    returnToApp();
    expect(fixture.lives, hasLength(2));
    final whole = aiAnswer(text: 'Your sleep was short.');
    fixture.live
      ..add(AnswerSnapshot(whole))
      ..add(AnswerDone(whole));
    await pumpEventQueue();
    expect(controller.messages.last.text, 'Your sleep was short.');
    expect(controller.busy, isFalse);
  });

  test('stop asks the server and waits for the end of the answer', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    await ask(controller, 'Why?');

    await controller.stop();
    verify(() => fixture.service.stop('a1')).called(1);
    expect(controller.stopping.value, isTrue);
    fixture.live.add(AnswerDone(aiAnswer(text: 'Your', stopped: true)));
    await pumpEventQueue();

    expect(controller.stopping.value, isFalse);
    expect(controller.messages.last.text, 'Your');
  });

  test('a stop that does not get through can be tried again', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    await ask(controller, 'Why?');
    when(() => fixture.service.stop(any())).thenThrow(noNetwork);
    await controller.stop();
    expect(controller.stopping.value, isFalse);
    expect(controller.problem.value, noNetwork);
    expect(controller.busy, isTrue);
  });

  test(
    'retry writes the same answer again, or puts the old one back',
    () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      fixture.serveChat('c1', [
        aiQuestion('Why?'),
        aiAnswer(text: 'Half', error: 'ai_timeout'),
      ]);
      await controller.openChat('c1');

      when(() => fixture.service.retry('a1')).thenThrow(noNetwork);
      await controller.retryAnswer();
      expect(controller.messages.last.text, 'Half');
      expect(controller.problem.value, noNetwork);
      expect(fixture.lives, isEmpty);

      when(
        () => fixture.service.retry('a1'),
      ).thenAnswer((_) => fixture.service.ask('', chatId: 'c1'));
      await controller.retryAnswer();
      expect(controller.messages, hasLength(1));
      expect(controller.live.value!.text, isEmpty);
      verify(() => fixture.service.answer('a1')).called(1);
    },
  );

  test('a failed question joins what was typed after it', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    Future<void> failWhileTyping(Future<void> Function() asking) async {
      final slow = Completer<AiAsked>();
      when(
        () => fixture.service.ask(any(), chatId: any(named: 'chatId')),
      ).thenAnswer((_) => slow.future);
      final asked = asking();
      controller.draft.value = 'And last week?';
      slow.completeError(noNetwork);
      await asked;
    }

    controller.draft.value = 'How did I sleep?';
    await failWhileTyping(controller.send);
    expect(controller.draft.value, 'How did I sleep?\nAnd last week?');

    // A starter is still on the page, so it stays out of the draft.
    await failWhileTyping(() => controller.askStarter('Why?'));
    expect(controller.draft.value, 'And last week?');
  });

  test('a return during a retry waits for the new answer', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    fixture.serveChat('c1', [
      aiQuestion('Why?'),
      aiAnswer(text: 'Half', error: 'ai_timeout'),
    ]);
    await controller.openChat('c1');
    final slow = Completer<AiAsked>();
    when(() => fixture.service.retry('a1')).thenAnswer((_) => slow.future);

    unawaited(controller.retryAnswer());
    leaveApp();
    returnToApp();
    expect(fixture.lives, isEmpty);

    slow.complete(
      const AiAsked(chatId: 'c1', questionId: 'q1', answerId: 'a1'),
    );
    await pumpEventQueue();
    expect(fixture.lives, hasLength(1));

    leaveApp();
    returnToApp();
    expect(fixture.lives, hasLength(2));
  });

  group('a lost connection', () {
    test('shows the answer when it ended meanwhile', () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      await ask(controller, 'Why?');
      fixture.serveChat('c1', [aiQuestion('Why?'), aiAnswer()]);

      fixture.live.addError(noNetwork);
      await pumpEventQueue();

      expect(controller.busy, isFalse);
      expect(controller.connectionLost.value, isFalse);
      expect(controller.messages, hasLength(2));
    });

    test('a saved copy proves nothing; a new network looks again', () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      await ask(controller, 'Why?');
      when(() => fixture.service.chat('c1')).thenAnswer((_) async {
        fixture.connectivity.markSavedCopy(aiAskedAt);
        return AiChat(id: 'c1', title: '', messages: [aiQuestion('Old')]);
      });

      fixture.live.addError(noNetwork);
      await pumpEventQueue();
      expect(controller.connectionLost.value, isTrue);
      expect(controller.live.value!.id, 'a1');
      expect(controller.messages.single.text, 'Why?');

      fixture.connectivity.markNetworkReply();
      fixture.regained.add([ConnectivityResult.wifi]);
      await pumpEventQueue();
      expect(controller.connectionLost.value, isFalse);
      expect(fixture.lives, hasLength(2));
    });

    test(
      'a refused stream of a running answer is not asked for again',
      () async {
        final fixture = AskFixture();
        final controller = await start(fixture);
        await ask(controller, 'Why?');
        fixture.serveChat('c1', [
          aiQuestion('Why?'),
          aiAnswer(text: 'Your', running: true),
        ]);
        fixture.live.addError(refusal(404, 'not_found'));
        await pumpEventQueue();
        expect(controller.connectionLost.value, isTrue);
        expect(controller.live.value!.text, 'Your');
        expect(fixture.lives, hasLength(1));
      },
    );
  });

  test('a past chat with a running answer is followed', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    fixture.serveChat('c2', [
      aiQuestion('Why?'),
      aiAnswer(id: 'a7', text: 'Your', running: true),
    ]);
    await controller.openChat('c2');
    verify(() => fixture.service.answer('a7')).called(1);
    expect(controller.messages, hasLength(1));
  });

  test(
    'an answer this page does not show appears when the server says busy',
    () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      fixture.serveChat('c1', [aiQuestion('Why?'), aiAnswer()]);
      await controller.openChat('c1');
      when(
        () => fixture.service.ask(any(), chatId: any(named: 'chatId')),
      ).thenThrow(refusal(409, 'ai_busy'));
      fixture.serveChat('c1', [
        aiQuestion('Why?'),
        aiAnswer(),
        aiQuestion('From another phone', id: 'q2'),
        aiAnswer(id: 'a2', text: '', running: true),
      ]);

      await ask(controller, 'Mine');

      expect(controller.messages.last.text, 'From another phone');
      expect(controller.live.value!.id, 'a2');
      expect(controller.draft.value, 'Mine');
      expect(controller.problem.value, isNull);
    },
  );

  test('a page that is gone follows no answer', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    final slow = Completer<AiAsked>();
    when(
      () => fixture.service.ask(any(), chatId: any(named: 'chatId')),
    ).thenAnswer((_) => slow.future);
    await Future.wait([
      ask(controller, 'Why?'),
      Future(() async {
        await Get.delete<AskController>();
        slow.complete(
          const AiAsked(chatId: 'c1', questionId: 'q1', answerId: 'a1'),
        );
      }),
    ]);

    expect(fixture.lives, isEmpty);
  });

  test('a new chat drops what the earlier one still sends', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    final slow = Completer<void>();
    fixture.serveChat('c1', [aiQuestion('Old'), aiAnswer()]);
    final chat = await fixture.service.chat('c1');
    when(() => fixture.service.chat('c1')).thenAnswer((_) async {
      await slow.future;
      return chat;
    });

    unawaited(controller.openChat('c1'));
    controller.newChat();
    slow.complete();
    await pumpEventQueue();

    expect(controller.blank, isTrue);
  });

  test(
    'deleting the open chat starts a new one, a failed delete does not',
    () async {
      final fixture = AskFixture();
      final controller = await start(fixture);
      fixture.serveChat('c1', [aiQuestion('Why?'), aiAnswer()]);
      await controller.loadChats();
      await controller.openChat('c1');

      when(() => fixture.service.deleteChat('c1')).thenThrow(noNetwork);
      expect(await controller.deleteChat('c1'), isFalse);
      expect(controller.messages, hasLength(2));

      when(() => fixture.service.deleteChat('c1')).thenAnswer((_) async {});
      expect(await controller.deleteChat('c1'), isTrue);
      expect(controller.blank, isTrue);
      expect([for (final chat in controller.chats.value!) chat.id], ['c2']);
    },
  );

  test('a question past 2000 characters cannot be sent', () async {
    final fixture = AskFixture();
    final controller = await start(fixture);
    controller.draft.value = '🌙' * 2001;
    expect(controller.canSend, isFalse);
    controller.draft.value = '🌙' * 2000;
    expect(controller.canSend, isTrue);
    controller.draft.value = '  \n';
    expect(controller.canSend, isFalse);
  });
}
