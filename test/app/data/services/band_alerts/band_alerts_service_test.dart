import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_provider.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/models/notification_caps.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

import '../../../modules/strap/controllers/strap_health_config_provider_test.dart' show MemoryStore;
import '../../../../support/fake_band_radio.dart';
import '../../../../support/fake_band_scanner.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeLink extends BandLink {
  _FakeLink() : super((_) {});
  bool ready = true;
  final List<(int, List<int>)> sent = [];

  int get callStarts => sent
      .where((s) =>
          s.$1 == 0x001e && s.$2.length > 6 && s.$2[5] == 0x03 && s.$2[6] == 0x00)
      .length;
  int get callEnds => sent
      .where((s) =>
          s.$1 == 0x001e && s.$2.length > 6 && s.$2[5] == 0x03 && s.$2[6] == 0x02)
      .length;

  @override
  bool get isCommsReady => ready;

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    if (!ready) throw StateError('Strap is not connected');
    sent.add((endpoint, List<int>.of(payload)));
  }

  @override
  Future<void> disconnect() async {
    ready = false;
    await super.disconnect();
  }
}

class _FakeSession extends BandSession {
  int connects = 0;
  _FakeLink? current;
  BandFailure? failure;

  @override
  BandLink? get link => current;

  @override
  bool get isReady => current?.isCommsReady ?? false;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    connects++;
    final fail = failure;
    if (fail != null) return BandConnectFailed(fail);
    return BandConnected(current = _FakeLink());
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

class _FakePermissions extends BandAlertsPermissions {
  BandAlertsReadiness readiness = const BandAlertsReadiness(
    notificationListenerGranted: true,
    phoneStateGranted: true,
    postNotificationsGranted: true,
  );
  int requests = 0;

  @override
  Future<BandAlertsReadiness> check(BandAlertsConfig config) async => readiness;

  @override
  Future<void> requestFor(BandAlertsConfig config) async => requests++;
}

class _FakeInit extends BandAlertsInitService {
  _FakeInit() : super(log: (_) {});
  final runs = <bool>[];
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<NotificationCaps> run(
    BandLink link, {
    required bool forwardCalls,
  }) async {
    runs.add(forwardCalls);
    await gate?.future;
    if (fail) throw StateError('setup');
    return NotificationCaps.v4;
  }
}

class _Rig {
  final store = MemoryStore();
  final permissions = _FakePermissions();
  final init = _FakeInit();
  final session = _FakeSession();
  late final BandSessionService band;
  late final BandAlertsService service;

  static Future<_Rig> create({
    bool enabled = false,
    bool allowlist = true,
    bool callsOnly = false,
    bool start = true,
    bool connected = true,
  }) async {
    final rig = _Rig();
    final auth = AuthKeyStorage(store: MemoryStore());
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac('AA:BB:CC:DD:EE:FF');
    rig.band = BandSessionService(
      session: rig.session,
      auth: auth,
      radio: FakeBandRadio(),
      scanner: FakeBandScanner(),
    );
    if (enabled) rig.store.data[bandAlertsEnabledKey] = '1';
    if (allowlist) {
      rig.store.data[bandAlertsAllowlistKey] = jsonEncode(['com.whatsapp']);
    }
    if (callsOnly) rig.store.data[bandAlertsCallsOnlyKey] = '1';
    rig.session.failure = connected ? null : BandFailure.unreachable;
    rig.service = BandAlertsService(
      band: rig.band,
      prefs: BandAlertsPrefsStorage(rig.store),
      appPatterns: BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(rig.store),
      ),
      callPattern: BandAlertsCallPattern(
        BandAlertsCallPatternStorage(rig.store),
      ),
      permissions: rig.permissions,
      strapInit: rig.init,
    );
    if (start) {
      rig.service.start();
      await settle();
    }
    return rig;
  }

  BandAlertsState get state => service.alerts.value;
  BandSessionOp get activeOp => band.snapshot.value.activeOp;
  String? get enabledStored => store.data[bandAlertsEnabledKey];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <String>[];
  var listens = 0;
  var cancels = 0;
  var failForegroundStart = false;
  MockStreamHandlerEventSink? events;

  setUp(() {
    calls.clear();
    listens = 0;
    cancels = 0;
    failForegroundStart = false;
    events = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel(bandAlertsMethodChannel),
      (call) async {
        calls.add(call.method);
        if (failForegroundStart && call.method == 'startForegroundService') {
          throw PlatformException(
            code: 'band_alerts_service',
            message: 'not allowed',
          );
        }
        return null;
      },
    );
    messenger.setMockStreamHandler(
      const EventChannel(bandAlertsEventChannel),
      MockStreamHandler.inline(
        onListen: (args, sink) {
          listens++;
          events = sink;
        },
        onCancel: (args) {
          cancels++;
          events = null;
        },
      ),
    );
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel(bandAlertsMethodChannel),
      null,
    );
    messenger.setMockStreamHandler(
      const EventChannel(bandAlertsEventChannel),
      null,
    );
  });

  final saved = VibrationPattern.tryFrom(const [100, 200, 300, 400])!;

  group('BandAlertsAppPatterns', () {
    test('loads on first use, not on construction', () async {
      final store = MemoryStore();
      await BandAlertsAppPatternsStorage(store).save({'com.whatsapp': saved});

      final patterns = BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(store),
      );
      await settle();
      expect(patterns.patterns.value, isEmpty);

      expect(
        patterns.patternFor('com.whatsapp'),
        VibrationSlot.appAlerts.defaultPattern,
      );
      await settle();
      expect(patterns.patternFor('com.whatsapp'), saved);
      expect(
        patterns.patternFor('com.other'),
        VibrationSlot.appAlerts.defaultPattern,
      );
    });

    test('setPattern persists and the map is unmodifiable', () async {
      final store = MemoryStore();
      final patterns = BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(store),
      );
      patterns.start();
      await settle();
      await patterns.setPattern('com.whatsapp', saved);

      final fresh = BandAlertsAppPatterns(BandAlertsAppPatternsStorage(store))
        ..start();
      await settle();
      expect(fresh.patternFor('com.whatsapp'), saved);
      expect(() => fresh.patterns.value['x'] = saved, throwsUnsupportedError);
    });
  });

  group('BandAlertsCallPattern', () {
    test('loads on first use, not on construction', () async {
      final store = MemoryStore();
      await BandAlertsCallPatternStorage(store).save(saved);

      final call = BandAlertsCallPattern(BandAlertsCallPatternStorage(store));
      await settle();
      expect(call.pattern.value, VibrationSlot.incomingCall.defaultPattern);

      expect(call.current, VibrationSlot.incomingCall.defaultPattern);
      await settle();
      expect(call.current, saved);
    });

    test('setPattern persists and updates the value', () async {
      final store = MemoryStore();
      final call = BandAlertsCallPattern(BandAlertsCallPatternStorage(store));
      call.start();
      await settle();
      await call.setPattern(saved);
      expect(call.pattern.value, saved);

      final fresh = BandAlertsCallPattern(BandAlertsCallPatternStorage(store))
        ..start();
      await settle();
      expect(fresh.current, saved);
    });
  });

  group('BandAlertsService', () {
    test('nothing runs until start, and start bootstraps once', () async {
      final rig = await _Rig.create(enabled: true, start: false);
      await settle();
      expect(rig.state.isLoading, isTrue);
      expect(rig.init.runs, isEmpty);
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls, isEmpty);

      rig.service
        ..start()
        ..start();
      await settle();
      expect(rig.init.runs.length, 1);
    });

    test('start re-arms alerts left on', () async {
      final rig = await _Rig.create(enabled: true, start: false);
      rig.service.start();
      await settle();
      expect(rig.state.isLoading, isFalse);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.init.runs, [true]);
      expect(calls, contains('startForegroundService'));
      expect(rig.state.lastForwardStatus, 'Ready — listening (1 app)');
      await expectLater(
        rig.band.open(BandSessionOp.sync),
        throwsA(
          isA<BandUnavailable>().having(
            (e) => e.message,
            'message',
            'Turn off band alerts before syncing',
          ),
        ),
      );
    });

    test('start keeps the choice when setup is no longer complete', () async {
      final rig = await _Rig.create(enabled: true, start: false);
      rig.permissions.readiness = const BandAlertsReadiness(
        phoneStateGranted: true,
      );
      rig.service.start();
      await settle();
      expect(rig.state.config.enabled, isTrue);
      expect(rig.enabledStored, '1');
      expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
      expect(rig.activeOp, BandSessionOp.none);
      expect(rig.init.runs, isEmpty);
    });

    test('enabling with setup incomplete saves the intent', () async {
      final rig = await _Rig.create();
      rig.permissions.readiness = const BandAlertsReadiness(
        phoneStateGranted: true,
      );
      expect(await rig.service.setEnabled(true), isFalse);
      expect(rig.state.config.enabled, isTrue);
      expect(rig.enabledStored, '1');
      expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
      expect(rig.init.runs, isEmpty);
    });

    test('boot with the strap out of range keeps the choice', () async {
      final rig = await _Rig.create(
        enabled: true,
        start: false,
        connected: false,
      );
      rig.service.start();
      await settle();
      expect(rig.enabledStored, '1');
      expect(rig.state.config.enabled, isTrue);
      expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
      expect(
        rig.state.errorMessage,
        'Could not connect. Close the Zepp app if it is open, then retry.',
      );
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls, isNot(contains('startForegroundService')));
    });

    test('turns on and off', () async {
      final rig = await _Rig.create(allowlist: false, callsOnly: true);
      expect(await rig.service.setEnabled(true), isTrue);
      expect(rig.enabledStored, '1');
      expect(
        rig.state.lastForwardStatus,
        'Ready — add apps to allowlist for message alerts',
      );

      expect(await rig.service.setEnabled(false), isTrue);
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls.last, 'stopForegroundService');
      expect(rig.enabledStored, '0');
      expect(rig.state.errorMessage, isNull);
    });

    test('a busy strap keeps the intent and retries', () async {
      final rig = await _Rig.create(allowlist: false, callsOnly: true);
      final lease = await rig.band.open(BandSessionOp.sync);
      expect(await rig.service.setEnabled(true), isFalse);
      expect(rig.state.runtime, BandAlertsRuntime.busy);
      expect(rig.state.errorMessage, 'Strap busy (sync)');
      expect(rig.enabledStored, '1');
      expect(rig.init.runs, isEmpty);
      expect(rig.activeOp, BandSessionOp.sync);

      lease.release();
      await rig.service.retry();
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.state.errorMessage, isNull);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
    });

    test('a failed strap setup keeps the intent and asks for setup', () async {
      final rig = await _Rig.create();
      rig.init.fail = true;
      expect(await rig.service.setEnabled(true), isFalse);
      expect(
        rig.state.errorMessage,
        'Strap setup failed — close Zepp if open, then retry',
      );
      expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
      expect(rig.enabledStored, '1');
      expect(rig.activeOp, BandSessionOp.none);
      expect(listens, 0);
    });

    test('a foreground service failure is not presented as forwarding', () async {
      final rig = await _Rig.create();
      failForegroundStart = true;
      expect(await rig.service.setEnabled(true), isFalse);
      expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
      expect(rig.state.isForwarding, isFalse);
      expect(rig.state.lastForwardStatus, isNull);
      expect(rig.state.config.enabled, isTrue);
      expect(rig.enabledStored, '1');
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls, contains('startForegroundService'));
      expect(calls, isNot(contains('stopForegroundService')));
    });

    test('a config change re-runs setup on the same lease', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      await rig.service.setForwardCalls(false);
      expect(rig.init.runs, [true, false]);
      expect(rig.session.connects, 1);
      expect(listens, 1);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.state.config.enabled, isTrue);
    });

    test('queued config updates see each other', () async {
      final rig = await _Rig.create(allowlist: false);
      final a = rig.service.togglePackage('com.whatsapp', true);
      final b = rig.service.togglePackage('org.telegram.messenger', true);
      await Future.wait([a, b]);
      expect(
        rig.store.data[bandAlertsAllowlistKey],
        jsonEncode(['com.whatsapp', 'org.telegram.messenger']),
      );
    });

    test('a superseded setup never acts after a newer one', () async {
      final rig = await _Rig.create();
      rig.init.gate = Completer<void>();
      final on = rig.service.setEnabled(true);
      final off = rig.service.setEnabled(false);
      await settle();
      expect(rig.init.runs.length, 1);

      rig.init.gate!.complete();
      expect(await on, isTrue);
      expect(await off, isTrue);
      expect(rig.state.config.enabled, isFalse);
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls.sublist(calls.length - 2), [
        'startForegroundService',
        'stopForegroundService',
      ]);
      expect(rig.enabledStored, '0');
    });

    test('losing the strap stops forwarding and keeps the choice', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      await rig.session.current!.disconnect();
      await settle();
      expect(rig.state.config.enabled, isTrue);
      expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
      expect(
        rig.state.errorMessage,
        'Strap disconnected. Retry when it is in range.',
      );
      expect(rig.enabledStored, '1');
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls.last, 'stopForegroundService');
      expect(cancels, 1, reason: 'the phone listener is closed');

      await rig.service.retry();
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.state.errorMessage, isNull);
      expect(rig.session.connects, 2);
    });

    test('two resume events make one activation', () async {
      final rig = await _Rig.create(enabled: true);
      await rig.session.current!.disconnect();
      await settle();
      expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
      final runs = rig.init.runs.length;

      rig.init.gate = Completer<void>();
      final first = rig.service.onAppResumed();
      final second = rig.service.onAppResumed();
      await settle();
      expect(rig.init.runs.length, runs + 1);

      rig.init.gate!.complete();
      await first;
      await second;
      expect(rig.init.runs.length, runs + 1);
      expect(rig.session.connects, 2);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
    });

    test('turning alerts off during a call sends the end command', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      final link = rig.session.current!;
      events!.success({'type': 'call_ring', 'source': 'phone'});
      await settle();
      expect(link.callStarts, 1);

      expect(await rig.service.setEnabled(false), isTrue);
      expect(link.callEnds, 1);
      expect(rig.enabledStored, '0');
      expect(rig.state.runtime, BandAlertsRuntime.off);
    });

    test('a revoked permission stops forwarding, a restore resumes once',
        () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      final runs = rig.init.runs.length;

      rig.permissions.readiness = const BandAlertsReadiness();
      await rig.service.onAppResumed();
      expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
      expect(rig.state.config.enabled, isTrue);
      expect(rig.enabledStored, '1');
      expect(rig.activeOp, BandSessionOp.none);

      rig.permissions.readiness = const BandAlertsReadiness(
        notificationListenerGranted: true,
        phoneStateGranted: true,
        postNotificationsGranted: true,
      );
      await rig.service.onAppResumed();
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.init.runs.length, runs + 1);

      await rig.service.onAppResumed();
      expect(rig.init.runs.length, runs + 1, reason: 'already forwarding');
    });

    test('a stale disconnect does not turn off a newer session', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      rig.init.gate = Completer<void>();
      final change = rig.service.setForwardCalls(false);
      await settle();
      final off = rig.service.setEnabled(false);
      final on = rig.service.setEnabled(true);
      await rig.session.current!.disconnect();
      await settle();

      rig.init.gate!.complete();
      await change;
      await off;
      await on;
      await settle();
      expect(rig.state.config.enabled, isTrue);
      expect(rig.state.errorMessage, isNull);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.session.connects, 2);
    });

    test('the forwarder reads live settings', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      events!.success({'type': 'app_notification', 'package': 'com.other'});
      await settle();
      expect(
        rig.state.lastForwardStatus,
        'ignored com.other — not in allowlist',
      );
    });
  });

  group('Riverpod adapters', () {
    Future<(ProviderContainer, BandAlertsService, _FakeInit, MemoryStore)>
    build({bool enabled = false, _FakePermissions? permissions}) async {
      final store = MemoryStore();
      await AuthKeyStorage(
        store: store,
      ).save('0102030405060708090a0b0c0d0e0f10');
      await AuthKeyStorage(store: store).saveMac('AA:BB:CC:DD:EE:FF');
      store.data[bandAlertsAllowlistKey] = jsonEncode(['com.whatsapp']);
      if (enabled) store.data[bandAlertsEnabledKey] = '1';
      final init = _FakeInit();
      final perms = permissions ?? _FakePermissions();
      final container = ProviderContainer(
        overrides: [
          authKeyStoreProvider.overrideWithValue(store),
          bandSessionTransportProvider.overrideWithValue(_FakeSession()),
          bandRadioProvider.overrideWithValue(FakeBandRadio()),
          bandAlertsServiceProvider.overrideWith((ref) {
            final service = BandAlertsService(
              band: ref.read(bandSessionServiceProvider),
              prefs: BandAlertsPrefsStorage(store),
              appPatterns: BandAlertsAppPatterns(
                BandAlertsAppPatternsStorage(store),
              ),
              callPattern: BandAlertsCallPattern(
                BandAlertsCallPatternStorage(store),
              ),
              permissions: perms,
              strapInit: init,
            );
            ref.onDispose(() => service.onDelete());
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);
      return (
        container,
        container.read(bandAlertsServiceProvider),
        init,
        store,
      );
    }

    test('reading the service does not start band alerts; reading the '
        'provider does', () async {
      final (container, _, init, _) = await build(enabled: true);
      await settle();
      expect(init.runs, isEmpty);

      expect(container.read(bandAlertsProvider).isLoading, isTrue);
      await settle();
      expect(container.read(bandAlertsProvider).isLoading, isFalse);
      expect(init.runs.length, 1);
    });

    test('the mirror is synchronous', () async {
      final (container, _, _, _) = await build(
        permissions: _FakePermissions()
          ..readiness = const BandAlertsReadiness(),
      );
      container.read(bandAlertsProvider);
      await settle();
      expect(
        await container.read(bandAlertsProvider.notifier).setEnabled(true),
        isFalse,
      );
      expect(
        container.read(bandAlertsProvider).runtime,
        BandAlertsRuntime.actionNeeded,
      );
      expect(container.read(bandAlertsProvider).config.enabled, isTrue);
    });

    test('alerts hold the one band lease', () async {
      final (container, _, _, _) = await build();
      container.read(bandAlertsProvider);
      await settle();
      expect(
        await container.read(bandAlertsProvider.notifier).setEnabled(true),
        isTrue,
      );
      expect(
        container.read(bandSessionProvider).activeOp,
        BandSessionOp.bandAlerts,
      );
    });

    test('app pattern saved through the adapter reaches the service', () async {
      final (container, service, _, _) = await build();
      container.read(bandAlertsAppPatternsProvider);
      await settle();
      final p = VibrationPattern.tryFrom(const [100, 200])!;
      await container
          .read(bandAlertsAppPatternsProvider.notifier)
          .setPattern('com.whatsapp', p);
      expect(container.read(bandAlertsAppPatternsProvider)['com.whatsapp'], p);
      expect(service.appPatterns.patternFor('com.whatsapp'), p);
    });
  });
}
