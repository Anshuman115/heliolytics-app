import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show DioException, RequestOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';

import '../../../support/ai_settings.dart';
import '../../../support/memory_settings.dart';

class _MockAi extends Mock implements AiSettingsService {}

const _path = '/auth/callback';
const _query = 'code=a%2Bb+c&state=S%3D';

Future<(int, String)> _ask(
  int port,
  String target, {
  String method = 'GET',
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:$port$target'),
    );
    final response = await request.close();
    final body = await response
        .transform(const SystemEncoding().decoder)
        .join();
    return (response.statusCode, body);
  } finally {
    client.close();
  }
}

Future<bool> _isOpen(int port) async {
  try {
    (await Socket.connect('127.0.0.1', port)).destroy();
    return true;
  } on SocketException {
    return false;
  }
}

/// A sign-in whose browser is the test.
class _Run {
  _Run({int port = 0, Duration limit = const Duration(minutes: 1)}) {
    when(() => ai.startChatGpt(any())).thenAnswer((call) async {
      this.port = call.positionalArguments.single as int;
      return const AiChatGptStart(
        attemptId: 'attempt',
        authorizeUrl: 'https://auth.example.com/?state=SENTINEL',
        redirectPath: _path,
      );
    });
    when(
      () => ai.finishChatGpt(any(), any()),
    ).thenAnswer((_) async => 'me@example.com');
    service = ChatGptSignInService(
      ai: ai,
      settings: testSettings,
      port: port,
      limit: limit,
      openBrowser: (url) async {
        opened.complete(url);
        return opens;
      },
    );
  }

  final _MockAi ai = _MockAi();
  late final ChatGptSignInService service;
  Completer<Uri> opened = Completer<Uri>();
  bool opens = true;
  late int port;
}

Matcher _fails(ChatGptProblem problem) => throwsA(
  isA<ChatGptSignInException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  test('the raw answer of the browser reaches the server', () async {
    final run = _Run();
    final done = run.service.signIn();
    expect((await run.opened.future).host, 'auth.example.com');
    expect(run.service.step.value, ChatGptStep.waiting);

    final (status, page) = await _ask(run.port, '$_path?$_query');

    expect(status, 200);
    expect(page, contains('Go back to Heliolytics'));
    expect(page, isNot(contains('code=')));
    expect(await done, isTrue);
    verify(() => run.ai.finishChatGpt('attempt', _query)).called(1);
    expect(run.service.step.value, ChatGptStep.idle);
    expect(await _isOpen(run.port), isFalse);
  });

  test('other paths and methods are refused and do not end the wait', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;

    expect((await _ask(run.port, '/?$_query')).$1, 404);
    expect((await _ask(run.port, '$_path/x?$_query')).$1, 404);
    expect((await _ask(run.port, '/favicon.ico')).$1, 404);
    expect((await _ask(run.port, '$_path?$_query', method: 'POST')).$1, 404);
    verifyNever(() => run.ai.finishChatGpt(any(), any()));

    expect((await _ask(run.port, '$_path?$_query')).$1, 200);
    expect(await done, isTrue);
  });

  test('a second answer is not taken', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;
    Future<int?> ask(String query) async {
      try {
        return (await _ask(run.port, '$_path?$query')).$1;
      } on IOException {
        return null;
      }
    }

    final answers = await Future.wait([ask('code=1'), ask('code=2')]);

    expect(await done, isTrue);
    expect(answers.where((status) => status == 200), hasLength(1));
    verify(() => run.ai.finishChatGpt(any(), any())).called(1);
  });

  test('a denied sign-in is handed on and reads as not signed in', () async {
    final run = _Run();
    const denied = 'error=access_denied&state=S';
    when(() => run.ai.finishChatGpt(any(), any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: '/',
        code: 'ai_sign_in_needed',
      ),
    );
    final done = expectLater(
      run.service.signIn(),
      _fails(ChatGptProblem.notSignedIn),
    );
    await run.opened.future;
    await _ask(run.port, '$_path?$denied');

    await done;
    verify(() => run.ai.finishChatGpt('attempt', denied)).called(1);
    expect(run.service.step.value, ChatGptStep.idle);
  });

  test(
    'a browser that never comes back times out and can be retried',
    () async {
      final run = _Run(limit: const Duration(milliseconds: 50));

      await expectLater(run.service.signIn(), _fails(ChatGptProblem.timedOut));
      expect(await _isOpen(run.port), isFalse);

      run.opened = Completer();
      await expectLater(run.service.signIn(), _fails(ChatGptProblem.timedOut));
    },
  );

  test('a taken port falls back to a free one', () async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    final run = _Run(port: other.port);
    final done = run.service.signIn();
    await run.opened.future;

    expect(run.port, isNot(other.port));
    await _ask(run.port, '$_path?$_query');
    expect(await done, isTrue);
  });

  test('cancel closes the listener without a failure', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;

    run.service.cancel();

    expect(await done, isFalse);
    expect(await _isOpen(run.port), isFalse);
    verifyNever(() => run.ai.finishChatGpt(any(), any()));
  });

  test('cancel before the browser opened stops it from opening', () async {
    final run = _Run();
    final start = Completer<AiChatGptStart>();
    when(() => run.ai.startChatGpt(any())).thenAnswer((_) => start.future);
    final done = run.service.signIn();
    await pumpEventQueue();
    run.service.cancel();
    expect(run.service.step.value, ChatGptStep.idle);

    start.completeError(StateError('late'));

    expect(await done, isFalse);
    expect(run.opened.isCompleted, isFalse);
    expect(run.service.takeInterrupted(), isFalse);
  });

  test('a sign-in the app did not survive is told once', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;
    expect(run.service.takeInterrupted(), isFalse, reason: 'it still runs');

    // The app starts again and finds what the stopped one left.
    final next = ChatGptSignInService(ai: run.ai, settings: testSettings);
    expect(next.takeInterrupted(), isTrue);
    expect(next.takeInterrupted(), isFalse);

    run.service.cancel();
    await done;
  });

  test('a sign-in that ended leaves nothing to tell', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;
    await _ask(run.port, '$_path?$_query');
    await done;
    await pumpEventQueue();
    expect(run.service.takeInterrupted(), isFalse);
  });

  test('a new attempt ends the one before it', () async {
    final run = _Run();
    final first = run.service.signIn();
    await run.opened.future;
    final firstPort = run.port;
    run.opened = Completer();

    final second = run.service.signIn();
    expect(await first, isFalse);
    await run.opened.future;

    expect(run.service.step.value, ChatGptStep.waiting);
    expect(run.port, isNot(firstPort));
    await _ask(run.port, '$_path?$_query');
    expect(await second, isTrue);
  });

  test('a phone without a browser says so', () async {
    final run = _Run()..opens = false;
    await expectLater(run.service.signIn(), _fails(ChatGptProblem.noBrowser));

    final service = ChatGptSignInService(
      ai: run.ai,
      settings: testSettings,
      port: 0,
      openBrowser: (_) => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
    );
    await expectLater(service.signIn(), _fails(ChatGptProblem.noBrowser));
  });

  test('a lost reply asks for the result and never sends twice', () async {
    for (final signedIn in [true, false]) {
      final run = _Run();
      when(
        () => run.ai.finishChatGpt(any(), any()),
      ).thenThrow(DioException(requestOptions: RequestOptions()));
      when(
        () => run.ai.refreshSettings(),
      ).thenAnswer((_) async => aiChatGpt(signedIn: signedIn));
      final done = run.service.signIn();
      unawaited(
        run.opened.future.then((_) => _ask(run.port, '$_path?$_query')),
      );

      await (signedIn
          ? expectLater(done, completion(isTrue))
          : expectLater(done, _fails(ChatGptProblem.notSignedIn)));
      verify(() => run.ai.finishChatGpt(any(), any())).called(1);
    }
  });

  test('a failure on the way back counts as a lost reply', () async {
    final run = _Run();
    when(() => run.ai.finishChatGpt(any(), any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/'),
    );
    when(() => run.ai.refreshSettings()).thenAnswer((_) async => aiChatGpt());
    final done = run.service.signIn();
    await run.opened.future;
    await _ask(run.port, '$_path?$_query');
    expect(await done, isTrue);

    when(() => run.ai.refreshSettings()).thenThrow(StateError('offline'));
    run.opened = Completer();
    final failed = expectLater(
      run.service.signIn(),
      _fails(ChatGptProblem.unconfirmed),
    );
    await run.opened.future;
    await _ask(run.port, '$_path?$_query');
    await failed;
  });

  test('an OpenAI failure is not a lost reply', () async {
    final run = _Run();
    when(() => run.ai.finishChatGpt(any(), any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: '/',
        code: 'ai_unreachable',
      ),
    );
    final done = expectLater(
      run.service.signIn(),
      throwsA(isA<ApiException>()),
    );
    await run.opened.future;
    await _ask(run.port, '$_path?$_query');
    await done;
    verifyNever(() => run.ai.refreshSettings());
  });

  test('neither the sign-in page nor the answer is logged', () async {
    final run = _Run();
    final done = run.service.signIn();
    await run.opened.future;
    await _ask(run.port, '$_path?code=SENTINEL');
    await done;

    for (final entry in AppLogger.instance.talker.history) {
      expect(entry.generateTextMessage(), isNot(contains('SENTINEL')));
    }
  });
}
