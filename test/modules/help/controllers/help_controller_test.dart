import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/feedback.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/modules/help/controllers/help_controller.dart';

import '../help_test_support.dart';
import '../../../support/memory_settings.dart';

void main() {
  late MockFeedbackService feedback;
  late FakeLogLines logStore;
  late FeedbackPendingStorage pending;
  late ConnectivityState connectivity;

  setUpAll(() {
    registerFallbackValue(formNote());
  });

  setUp(() async {
    feedback = MockFeedbackService();
    logStore = FakeLogLines();
    pending = FeedbackPendingStorage(testSettings);
    connectivity = ConnectivityState();
    when(() => feedback.submit(any())).thenAnswer((_) async => receivedReply());
  });

  HelpController newController() => helpController(
    feedback: feedback,
    pending: pending,
    connectivity: connectivity,
    logStore: logStore,
  );

  const ApiException server = ApiException(
    type: ApiFailureType.serverError,
    path: '/api/feedback',
  );

  group('navigation', () {
    test('starts on the dots guide, then FAQ, answer and back', () {
      final controller = newController();

      expect(controller.state, HelpState.readTheDots);

      controller.openFaq();
      expect(controller.state, HelpState.faqList);

      controller.openAnswer(2);
      expect(controller.state, HelpState.anAnswer);
      expect(controller.answerIndex, 2);

      controller.back();
      expect(controller.state, HelpState.faqList);

      controller.openFeedbackForm();
      expect(controller.state, HelpState.feedbackForm);

      controller.back();
      expect(controller.state, HelpState.readTheDots);
      controller.onClose();
    });
  });

  group('form', () {
    test('canSend needs a kind and non blank text', () {
      final controller = newController();

      expect(controller.canSend, isFalse);

      controller.setText('Hello');
      expect(controller.canSend, isFalse, reason: 'no kind yet');

      controller.setKind(FeedbackKind.hello);
      expect(controller.canSend, isTrue);

      controller.setText('   ');
      expect(controller.canSend, isFalse, reason: 'blank text');
      controller.onClose();
    });

    test('text is truncated at the 500 character cap', () {
      final controller = newController();

      controller.setText('a' * 600);

      expect(controller.text.value.length, HelpController.maxTextLength);
      expect(controller.text.value, 'a' * 500);
      controller.onClose();
    });

    test('the log attaches only when toggled, as the last 200 lines', () async {
      final lines = [for (var i = 0; i < 250; i++) 'line $i'];
      logStore.lines = lines;

      var sentLog = 'unset';
      when(() => feedback.submit(any())).thenAnswer((invocation) async {
        sentLog = (invocation.positionalArguments.first as FeedbackNote).log!;
        return receivedReply();
      });

      final controller = newController();
      controller.openFeedbackForm();
      controller.setKind(FeedbackKind.bug);
      controller.setText('Sleep strip is hard to read at night.');

      await controller.send();
      expect(sentLog, 'unset', reason: 'no log until toggled');

      controller.setAttachLog(true);
      await controller.send();

      final expected = lines.sublist(50).join('\n');
      expect(sentLog, expected);
      expect(sentLog.split('\n').length, 200);
      expect(sentLog, startsWith('line 50\n'));
      expect(sentLog, endsWith('line 249'));
      controller.onClose();
    });
  });

  group('send', () {
    test('saves the trimmed note before posting, then clears it', () async {
      final controller = newController();
      controller.openFeedbackForm();
      controller.setKind(FeedbackKind.bug);
      controller.setText('  Sleep strip is hard to read at night.  ');

      final pendingAtSend = <Map<String, dynamic>?>[];
      when(() => feedback.submit(any())).thenAnswer((_) async {
        pendingAtSend.add(pendingNoteJson());
        return receivedReply();
      });

      await controller.send();

      expect(pendingAtSend.single, formNote().toJson());
      expect(await pending.read(), isNull, reason: 'cleared after send');
      expect(controller.state, HelpState.feedbackSent);
      expect(controller.sending.value, isFalse);
      controller.onClose();
    });

    test('a failed send keeps the note and shows the failed state', () async {
      when(() => feedback.submit(any())).thenAnswer((_) async => throw server);
      final controller = newController();
      controller.openFeedbackForm();
      controller.setKind(FeedbackKind.bug);
      controller.setText('Sleep strip is hard to read at night.');

      await controller.send();

      expect(controller.state, HelpState.sendFailed);
      expect(controller.sendError, isNotNull);
      final stored = await pending.read();
      expect(stored?.toJson(), formNote().toJson());
      controller.onClose();
    });

    test('a reply that did not receive the note keeps it stored', () async {
      when(() => feedback.submit(any())).thenAnswer(
        (_) async => const FeedbackReply(id: 'fb_02', received: false),
      );
      final controller = newController();
      controller.openFeedbackForm();
      controller.setKind(FeedbackKind.bug);
      controller.setText('Sleep strip is hard to read at night.');

      await controller.send();

      expect(controller.state, HelpState.sendFailed);
      expect((await pending.read())?.toJson(), formNote().toJson());
      controller.onClose();
    });

    test('a second send while one runs does nothing', () {
      fakeAsync((async) {
        final inFlight = Completer<FeedbackReply>();
        when(() => feedback.submit(any())).thenAnswer((_) => inFlight.future);
        final controller = newController();
        controller.openFeedbackForm();
        controller.setKind(FeedbackKind.bug);
        controller.setText('Sleep strip is hard to read at night.');

        final first = controller.send();
        async.flushMicrotasks();
        expect(controller.sending.value, isTrue);
        expect(controller.state, HelpState.sending);

        final second = controller.send();
        async.flushMicrotasks();
        inFlight.complete(receivedReply());
        async.flushMicrotasks();
        unawaited(Future.wait([first, second]));

        verify(() => feedback.submit(any())).called(1);
        expect(controller.state, HelpState.feedbackSent);
        controller.onClose();
      });
    });

    test('a sent note is not left in the form', () async {
      when(() => feedback.submit(any())).thenAnswer((_) async => receivedReply());
      final controller = newController();
      controller.openFeedbackForm();
      controller.setKind(FeedbackKind.bug);
      controller.setText('Sleep strip is hard to read at night.');
      await controller.send();

      controller.dismissSent();

      expect(controller.text.value, isEmpty);
      expect(controller.kind.value, isNull);
      controller.onClose();
    });
  });

  group('resend', () {
    test('init resends a stored note once when online', () {
      fakeAsync((async) {
        pending.save(formNote());
        async.flushMicrotasks();
        final controller = newController();

        controller.onInit();
        async.flushMicrotasks();

        final sent = verify(() => feedback.submit(captureAny())).captured;
        expect(sent.length, 1);
        expect((sent.single as FeedbackNote).toJson(), formNote().toJson());
        expect(async.pendingTimers, isEmpty);
        controller.onClose();
      });
    });

    test('init offline sends nothing until the phone comes back online', () {
      fakeAsync((async) {
        pending.save(formNote());
        async.flushMicrotasks();
        connectivity.offline.value = true;
        final controller = newController();

        controller.onInit();
        async.flushMicrotasks();
        verifyNever(() => feedback.submit(any()));

        connectivity.offline.value = false;
        async.flushMicrotasks();

        final sent = verify(() => feedback.submit(captureAny())).captured;
        expect(sent.length, 1);
        expect((sent.single as FeedbackNote).toJson(), formNote().toJson());
        controller.onClose();
      });
    });

    test('a reconnect resend never runs while a send is in flight', () {
      fakeAsync((async) {
        pending.save(formNote());
        async.flushMicrotasks();
        connectivity.offline.value = true;
        final inFlight = Completer<FeedbackReply>();
        when(() => feedback.submit(any())).thenAnswer((_) => inFlight.future);
        final controller = newController();

        controller.onInit();
        async.flushMicrotasks();
        controller.openFeedbackForm();
        controller.setKind(FeedbackKind.idea);
        controller.setText('Bigger dots at night.');
        final sendingFuture = controller.send();
        async.flushMicrotasks();
        expect(controller.sending.value, isTrue);

        connectivity.offline.value = false;
        async.flushMicrotasks();
        verify(() => feedback.submit(any())).called(1);

        inFlight.complete(receivedReply());
        async.flushMicrotasks();
        unawaited(sendingFuture);
        controller.onClose();
      });
    });

    test('a resend of an owed note leaves the page alone', () {
      fakeAsync((async) {
        pending.save(formNote());
        async.flushMicrotasks();
        when(() => feedback.submit(any())).thenAnswer((_) async => throw server);
        final controller = newController();

        controller.onInit();
        async.flushMicrotasks();

        expect(controller.state, HelpState.readTheDots);
        controller.onClose();
      });
    });
  });
}
