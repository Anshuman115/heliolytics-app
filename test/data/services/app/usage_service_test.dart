import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../../../support/usage_support.dart';

/// A real HTTP server, so the tests see all that leaves the phone.
void main() {
  // The live binding leaves real HTTP alone; the default one blocks it.
  final binding = LiveTestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late HttpServer server;
  late List<Map<String, dynamic>> events;
  late List<HttpHeaders> headers;
  late DateTime now;

  setUp(() async {
    events = [];
    headers = [];
    now = DateTime.utc(2027, 1, 2, 9);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      headers.add(request.headers);
      events.add(
        jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>,
      );
      await request.response.close();
    });
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  tearDown(() async {
    resetGetx();
    await server.close(force: true);
  });

  UsageService start({String siteId = 'site'}) => Get.put(
    testUsage(
      siteId: siteId,
      url: 'http://127.0.0.1:${server.port}/beat/track',
      now: () => now,
    ),
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 150));

  List<Object?> screens() => [for (final event in events) event['pathname']];

  test('a screen sends these fields and no others', () async {
    start().openScreen('/night/:dayKey');
    await settle();

    final id = testSettings.getString(UsageService.installIdKey);
    expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(events.single, {
      'type': 'pageview',
      'site_id': 'site',
      'hostname': 'com.heliolytics.heliolytics',
      'pathname': '/night/:dayKey',
      'anonymous_id': id,
      'tag': '1.3.2',
    });
    expect(
      headers.single.value('user-agent'),
      'Heliolytics/1.3.2 (Linux; Android 15)',
    );
    expect(headers.single['authorization'], isNull);
    expect(headers.single['cookie'], isNull);
  });

  test('sends nothing without a site ID', () async {
    start(siteId: '')
      ..openScreen('/')
      ..syncEnded(const SyncNothingNew())
      ..uncaughtError(StateError('x'), StackTrace.current);
    await settle();

    expect(events, isEmpty);
    expect(testSettings.getString(UsageService.installIdKey), isNull);
  });

  test('off stops everything, deletes the number and is kept', () async {
    final usage = start()..openScreen('/');
    await settle();
    final first = testSettings.getString(UsageService.installIdKey);

    await usage.setShared(false);
    usage
      ..openScreen('/strap')
      ..syncEnded(const SyncNothingNew())
      ..uncaughtError(StateError('x'), StackTrace.current);
    await settle();

    expect(events, hasLength(1));
    expect(testSettings.getString(UsageService.installIdKey), isNull);
    expect(testUsage(siteId: 'site').shared.value, isFalse);

    await usage.setShared(true);
    await settle();
    expect(events, hasLength(2));
    expect(events.last['anonymous_id'], isNot(first));
  });

  test('home is named after its tab', () async {
    final usage = start()..openScreen('/');
    await settle();
    usage.openTab('trends');
    await settle();
    usage.openScreen('/strap');
    await settle();
    usage.openTab('you');
    await settle();
    usage.openScreen('/');
    await settle();

    expect(screens(), ['/today', '/trends', '/strap', '/you']);
  });

  test('going back over several pages counts only the last', () async {
    final usage = start()..openScreen('/strap/alarms');
    await settle();
    usage
      ..openScreen('/strap')
      ..openScreen('/')
      ..openTab('trends');
    await settle();

    expect(screens(), ['/strap/alarms', '/trends']);
  });

  test(
    'a return after 30 minutes is a new visit, a short one is not',
    () async {
      start().openScreen('/');
      await settle();

      Future<void> leaveFor(Duration away) async {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          binding.handleAppLifecycleStateChanged(state);
        }
        now = now.add(away);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          binding.handleAppLifecycleStateChanged(state);
        }
        await settle();
      }

      await leaveFor(const Duration(minutes: 29));
      expect(events, hasLength(1));
      await leaveFor(const Duration(minutes: 30));
      expect(screens(), ['/today', '/today']);
    },
  );

  test('an error sends its type and place, never its message', () async {
    const secret = 'https://my.server.example hrv 52 AA:BB:CC:DD:EE:FF';
    final stack = StackTrace.fromString(
      '#0      _parse (dart:core/uri.dart:10:5)\n'
      '#1      SleepService.load.<anonymous closure> '
      '(package:heliolytics/data/services/health/sleep_service.dart:40:7)\n'
      '<asynchronous suspension>\n'
      '$secret\n'
      '#2      $secret (package:heliolytics/a.dart:1:1)\n'
      '#3      main (file:///Users/someone/a.dart:1:1)\n',
    );
    final usage = start()..openScreen('/night/:dayKey');
    await settle();
    usage
      ..uncaughtError(const FormatException(secret, secret), stack)
      ..uncaughtError(const FormatException(secret, secret), stack);
    await settle();

    expect(events, hasLength(2));
    expect(events.last['event_name'], 'FormatException');
    expect(events.last['pathname'], '/night/:dayKey');
    expect(jsonDecode(events.last['properties'] as String), {
      'message':
          'FormatException at '
          'package:heliolytics/data/services/health/sleep_service.dart:40:7',
      'stack':
          '#0      _parse (dart:core/uri.dart:10:5)\n'
          '#1      SleepService.load.<anonymous closure> '
          '(package:heliolytics/data/services/health/sleep_service.dart:40:7)',
    });
    expect(jsonEncode(events), isNot(contains('my.server')));
  });

  for (final (outcome, sent) in <(SyncRunOutcome, Map<String, String>)>[
    (const SyncAccepted(storedRows: 812), {'result': 'done'}),
    (const SyncAccepted(partial: true), {'result': 'partial'}),
    (const SyncNothingNew(), {'result': 'nothing_new'}),
    (const SyncFailed('waits', held: true), {'result': 'waiting'}),
    (
      const SyncFailed(
        'https://my.server.example said no',
        cause: SyncFailureCause.linkDropped,
        failureType: ApiFailureType.serverBusy,
      ),
      {'result': 'failed', 'cause': 'linkDropped', 'server': 'serverBusy'},
    ),
  ]) {
    test('a sync that ends as $sent sends just that', () async {
      start().syncEnded(outcome);
      await settle();

      expect(events.single['event_name'], 'sync');
      expect(jsonDecode(events.single['properties'] as String), sent);
    });
  }

  test('a sync with the app closed is not counted', () async {
    final usage = start();
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    usage.syncEnded(const SyncNothingNew());
    await settle();

    expect(events, isEmpty);
  });

  test('a server that is away breaks nothing', () async {
    final usage = start();
    await server.close(force: true);
    usage
      ..openScreen('/')
      ..syncEnded(const SyncNothingNew());
    await settle();

    expect(events, isEmpty);
  });
}
