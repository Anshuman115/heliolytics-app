import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/notification_caps.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';

import '../../../support/memory_settings.dart';
import '../../../support/memory_store.dart';
import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeLink extends BandLink {
  _FakeLink() : super((_) {});
  bool ready = true;
  final List<(int, List<int>)> sent = [];

  @override
  bool wentSilent = false;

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

  /// Low-power connects started, and the one still waiting for the strap.
  int waits = 0;
  Completer<BandConnectResult>? _wait;
  void Function()? _onReturned;

  bool get waiting => _wait != null;

  /// The GATT link of the low-power connect is up; its handshake is running.
  void strapReached() => _onReturned!();

  void handshakeDone() {
    failure = null;
    _wait!.complete(BandConnected(current = _FakeLink()));
    _wait = null;
  }

  @override
  Future<BandConnectResult> connectWhenInRange({
    required String mac,
    required Uint8List authKey,
    required void Function() onReturned,
    required void Function(BandConnectFailed) onTryFailed,
  }) {
    waits++;
    _onReturned = onReturned;
    return (_wait = Completer<BandConnectResult>()).future;
  }

  /// The strap is back in range and its handshake ends with [handshake].
  void strapReturns({BandFailure? handshake}) {
    failure = null;
    final wait = _wait!;
    _wait = null;
    _onReturned!();
    wait.complete(
      handshake == null
          ? BandConnected(current = _FakeLink())
          : BandConnectFailed(handshake, strapInRange: true),
    );
  }

  void _dropWait() {
    _wait?.complete(const BandConnectFailed(BandFailure.interrupted));
    _wait = null;
  }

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
    _dropWait();
    final fail = failure;
    if (fail != null) return BandConnectFailed(fail);
    return BandConnected(current = _FakeLink());
  }

  @override
  Future<void> disconnect() async {
    _dropWait();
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
  final store = testSettings;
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
    final auth = AuthKeyStorage(
      store: MemoryStore(),
      settings: testSettings,
    );
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac('AA:BB:CC:DD:EE:FF');
    rig.band = BandSessionService(
      session: rig.session,
      auth: auth,
      radio: FakeBandRadio(),
      scanner: FakeBandScanner(),
    );
    if (enabled) await rig.store.set(bandAlertsEnabledKey, true);
    if (allowlist) {
      await rig.store.set(bandAlertsAllowlistKey, jsonEncode(['com.whatsapp']));
    }
    if (callsOnly) await rig.store.set(bandAlertsCallsOnlyKey, true);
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
      phoneOptions: PhoneAlertOptionsService(rig.store),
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
  bool? get enabledStored => store.getBool(bandAlertsEnabledKey);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <String>[];

  /// What the notification was told: true for connected, false for waiting.
  final strapShown = <Object?>[];
  var listens = 0;
  var cancels = 0;
  var failForegroundStart = false;
  MockStreamHandlerEventSink? events;

  setUp(() {
    calls.clear();
    strapShown.clear();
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
        if (call.method == 'setStrapConnected') strapShown.add(call.arguments);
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
      final store = testSettings;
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

    test('the saved app buzz covers apps without their own pattern', () async {
      final options = PhoneAlertOptionsService(testSettings);
      final patterns = BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(testSettings),
        fallback: () => options.current.appBuzz?.pattern,
      );
      await patterns.setPattern('com.whatsapp', saved);
      expect(
        patterns.patternFor('com.other'),
        VibrationSlot.appAlerts.defaultPattern,
        reason: 'never saved',
      );

      await options.save(
        const PhoneAlertOptions(appBuzz: AppBuzz(preset: 'long')),
      );

      expect(patterns.patternFor('com.other').onOffMs, [1200, 600]);
      expect(patterns.patternFor('com.whatsapp'), saved);
    });

    test('setPattern persists and the map is unmodifiable', () async {
      final store = testSettings;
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
      final store = testSettings;
      await BandAlertsCallPatternStorage(store).save(saved);

      final call = BandAlertsCallPattern(BandAlertsCallPatternStorage(store));
      await settle();
      expect(call.pattern.value, VibrationSlot.incomingCall.defaultPattern);

      expect(call.current, VibrationSlot.incomingCall.defaultPattern);
      await settle();
      expect(call.current, saved);
    });

    test('setPattern persists and updates the value', () async {
      final store = testSettings;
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
            'Strap busy (band alerts)',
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
      expect(rig.enabledStored, isTrue);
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
      expect(rig.enabledStored, isTrue);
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
      expect(rig.enabledStored, isTrue);
      expect(rig.state.config.enabled, isTrue);
      expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
      expect(
        rig.state.errorMessage,
        'Could not connect. Close the Zepp app if it is open, then retry.',
      );
      expect(rig.activeOp, BandSessionOp.none);
      expect(rig.session.waiting, isTrue);
      expect(calls, ['startForegroundService', 'setStrapConnected']);
      expect(strapShown, [false]);

      rig.session.strapReturns();
      await settle();
      expect(strapShown, [false, true]);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(calls, isNot(contains('stopForegroundService')));
    });

    test('turns on and off', () async {
      final rig = await _Rig.create(allowlist: false, callsOnly: true);
      expect(await rig.service.setEnabled(true), isTrue);
      expect(rig.enabledStored, isTrue);
      expect(
        rig.state.lastForwardStatus,
        'Ready — add apps to allowlist for message alerts',
      );

      expect(await rig.service.setEnabled(false), isTrue);
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls.last, 'stopForegroundService');
      expect(rig.enabledStored, isFalse);
      expect(rig.state.errorMessage, isNull);
    });

    test('a busy strap keeps the intent and retries', () async {
      final rig = await _Rig.create(allowlist: false, callsOnly: true);
      final lease = await rig.band.open(BandSessionOp.sync);
      expect(await rig.service.setEnabled(true), isFalse);
      expect(rig.state.runtime, BandAlertsRuntime.busy);
      expect(rig.state.errorMessage, 'Strap busy (sync)');
      expect(rig.enabledStored, isTrue);
      expect(rig.init.runs, isEmpty);
      expect(rig.activeOp, BandSessionOp.sync);

      lease.release();
      await rig.service.retry();
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.state.errorMessage, isNull);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
    });

    test('alerts wait out a health settings read, then arm', () async {
      final rig = await _Rig.create(allowlist: false, callsOnly: true);
      final read = await rig.band.open(BandSessionOp.strapConfig);

      final enabled = rig.service.setEnabled(true);
      await settle();
      expect(rig.activeOp, BandSessionOp.strapConfig);
      expect(rig.init.runs, isEmpty);

      read.release();
      expect(await enabled, isTrue);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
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
      expect(rig.enabledStored, isTrue);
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
      expect(rig.enabledStored, isTrue);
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
        rig.store.getString(bandAlertsAllowlistKey),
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
      expect(calls.last, 'stopForegroundService');
      expect(rig.enabledStored, isFalse);
    });

    test('a drop while a sync holds the strap shows as waiting', () async {
      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);

      await rig.service.yieldFor(() async {
        await rig.session.current!.disconnect();
        await settle();
        expect(strapShown.last, isFalse);
      });
    });

    test('the strap reported near twice at a cold start makes one attempt',
        () async {
      final rig = await _Rig.create(
        enabled: true,
        start: false,
        connected: false,
      );

      await Future.wait([
        rig.service.onStrapNear(),
        rig.service.onStrapNear(),
      ]);
      await settle();

      expect(rig.session.connects, 1);
      expect(rig.session.waits, 1);
    });

    test('the strap reported near joins the attempt, before and after GATT '
        'connects', () async {
      final rig = await _Rig.create(enabled: true, connected: false);
      expect(rig.session.waiting, isTrue);

      await rig.service.onStrapNear();
      expect(rig.session.connects, 1);
      expect(rig.session.waits, 1);
      expect(rig.session.waiting, isTrue);

      rig.session.strapReached();
      final near = rig.service.onStrapNear();
      final sync = rig.band.open(BandSessionOp.sync);
      await settle();
      expect(rig.session.connects, 1);
      expect(rig.session.waiting, isTrue);

      rig.session.handshakeDone();
      (await sync).release();
      await near;
      await settle();

      expect(rig.session.connects, 1);
      expect(rig.session.waits, 1);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
    });

    test('a disconnect while others joined the handshake stops them all',
        () async {
      final rig = await _Rig.create(enabled: true, connected: false);
      rig.session.strapReached();
      final sync = expectLater(
        rig.band.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      await settle();

      await rig.band.disconnect();
      await sync;
      await settle();

      expect(rig.session.connects, 1);
      expect(rig.band.snapshot.value.isConnected, isFalse);
    });

    for (final MapEntry(key: name, value: action) in {
      'turning alerts on': (BandAlertsService s) => s.setEnabled(true),
      'Retry': (BandAlertsService s) => s.retry(),
    }.entries) {
      test('a cold start stays off a disconnected strap until $name', () async {
        await testSettings.set(strapConnectHoldStorageKey, true);
        final rig = await _Rig.create(enabled: true);
        await rig.service.onAppResumed();
        expect(rig.session.connects, 0);
        expect(rig.session.waits, 0);

        await action(rig.service);
        await settle();

        expect(rig.session.connects, 1);
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      });
    }

    test('losing the strap pauses forwarding and keeps the choice', () async {

      final rig = await _Rig.create();
      expect(await rig.service.setEnabled(true), isTrue);
      await rig.session.current!.disconnect();
      await settle();
      expect(rig.state.config.enabled, isTrue);
      expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
      expect(
        rig.state.errorMessage,
        'Strap disconnected. Alerts resume when it is in range.',
      );
      expect(strapShown, [false, true, false]);
      expect(rig.enabledStored, isTrue);
      expect(rig.activeOp, BandSessionOp.none);
      expect(calls, isNot(contains('stopForegroundService')));
      expect(cancels, 1, reason: 'the phone listener is closed');

      await rig.service.retry();
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.state.errorMessage, isNull);
      expect(rig.session.connects, 2);
      expect(rig.session.waiting, isFalse);
    });

    group('waiting for a strap that went out of range', () {
      Future<_Rig> lost() async {
        final rig = await _Rig.create(enabled: true);
        rig.session.failure = BandFailure.unreachable;
        await rig.session.current!.disconnect();
        await settle();
        expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
        expect(rig.session.waits, 1);
        expect(rig.session.waiting, isTrue);
        return rig;
      }

      test('a drop with both running: live HR and alerts both come back', () async {
        final rig = await _Rig.create(enabled: true);
        final live = await rig.band.open(BandSessionOp.liveHr);

        rig.session.failure = BandFailure.unreachable;
        await rig.session.current!.disconnect();
        live.release();
        await settle();
        rig.session.strapReturns();
        await settle();
        await rig.band.open(BandSessionOp.liveHr);

        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
        expect(rig.band.snapshot.value.liveHr, isTrue);
        expect(rig.session.connects, 1);
      });

      test('the strap coming back resumes forwarding by itself', () async {
        final rig = await lost();
        await rig.band.onAppPaused();
        expect(rig.session.waiting, isTrue, reason: 'pause keeps the wait');

        rig.session.strapReturns();
        await settle();

        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
        expect(rig.state.errorMessage, isNull);
        expect(rig.activeOp, BandSessionOp.bandAlerts);
        expect(rig.session.connects, 1, reason: 'no direct connect');
        expect(calls, isNot(contains('stopForegroundService')));
        events!.success({'type': 'call_ring', 'source': 'phone'});
        await settle();
        expect(rig.session.current!.callStarts, 1);

        rig.session.failure = BandFailure.unreachable;
        await rig.session.current!.disconnect();
        await settle();
        expect(rig.session.waits, 2, reason: 'a second loss waits again');
      });

      test('turning alerts off ends the wait', () async {
        final rig = await lost();
        await rig.service.setEnabled(false);
        await settle();

        expect(rig.session.waiting, isFalse);
        expect(rig.session.waits, 1);
        expect(rig.state.runtime, BandAlertsRuntime.off);
        expect(calls.last, 'stopForegroundService');
      });

      test('a permission lost by the next resume ends the wait', () async {
        final rig = await lost();
        rig.permissions.readiness = const BandAlertsReadiness();
        await rig.service.onAppResumed();
        await settle();

        expect(rig.session.waiting, isFalse);
        expect(rig.session.waits, 1);
        expect(rig.state.runtime, BandAlertsRuntime.actionNeeded);
        expect(calls.last, 'stopForegroundService');
      });

      test('a rejected key ends the wait', () async {
        final rig = await lost();
        rig.session.strapReturns(handshake: BandFailure.keyRejected);
        await settle();

        expect(rig.session.waiting, isFalse);
        expect(rig.session.waits, 1);
        expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
        expect(
          rig.state.errorMessage,
          'The strap rejected the auth key. Enter the key again.',
        );
        expect(calls.last, 'stopForegroundService');
      });

      final ends = <String, Future<void> Function(BandSessionService)>{
        'an explicit disconnect': (band) => band.disconnect(),
        'forgetting the strap': (band) => band.forget(),
        'a new pairing': (band) => band.pairWith('11:22:33:44:55:66'),
      };
      for (final end in ends.entries) {
        test('${end.key} ends the wait', () async {
          final rig = await lost();
          await end.value(rig.band);
          await settle();

          expect(rig.session.waiting, isFalse);
          expect(rig.session.waits, 1);
          expect(rig.session.connects, 1);
          expect(rig.state.config.enabled, isTrue);
          expect(calls.last, 'stopForegroundService');
        });

        test('${end.key} while forwarding starts no wait', () async {
          final rig = await _Rig.create(enabled: true);
          await end.value(rig.band);
          await settle();

          expect(rig.session.waits, 0);
          expect(rig.session.connects, 1);
          expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
          expect(calls.last, 'stopForegroundService');
        });
      }

      test('a sync takes the strap and alerts resume after it', () async {
        final rig = await lost();
        rig.session.failure = null;

        final op = await rig.service.yieldFor(
          () => rig.band.withLink(BandSessionOp.sync, (_) async {
            expect(rig.session.waiting, isFalse);
            return rig.activeOp;
          }),
        );
        await settle();

        expect(op, BandSessionOp.sync);
        expect(rig.session.connects, 2);
        expect(rig.session.waits, 1);
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
        expect(calls, isNot(contains('stopForegroundService')));
      });

      test('alerts and live HR both come back after a drop', () async {
        final rig = await lost();
        rig.session.failure = null;

        final lease = await rig.band.open(BandSessionOp.liveHr);
        await settle();
        expect(rig.activeOp, BandSessionOp.bandAlerts);
        expect(rig.band.snapshot.value.liveHr, isTrue);
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);

        lease.release();
        await settle();
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      });

      test('a sync that cannot reach the strap goes back to the wait', () async {
        final rig = await lost();
        await expectLater(
          rig.service.yieldFor(
            () => rig.band.withLink(BandSessionOp.sync, (_) async {}),
          ),
          throwsA(isA<BandUnavailable>()),
        );
        await settle();

        expect(rig.session.waits, 2);
        expect(rig.session.waiting, isTrue);
      });

      test('a failed handshake holds until the next app resume', () async {
        final rig = await lost();
        rig.session.strapReturns(handshake: BandFailure.protocol);
        await settle();
        expect(rig.session.waits, 1);
        expect(rig.session.connects, 1);
        expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);

        await rig.service.onAppResumed();
        await settle();
        expect(rig.session.connects, 2);
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      });

      test('a strap lost during alert setup is waited for', () async {
        final rig = await lost();
        rig.init.gate = Completer<void>();
        rig.session.strapReturns();
        await settle();
        rig.session.current!.wentSilent = true;
        await rig.session.current!.disconnect();
        rig.init
          ..fail = true
          ..gate!.complete();
        await settle();
        expect(rig.state.runtime, BandAlertsRuntime.waitingForStrap);
        expect(rig.session.waits, 2);

        rig.init
          ..fail = false
          ..gate = null;
        rig.session.strapReturns();
        await settle();
        expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      });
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
      expect(rig.enabledStored, isFalse);
      expect(rig.state.runtime, BandAlertsRuntime.off);
    });

    test('a resume rereads permissions while alerts are off', () async {
      final rig = await _Rig.create();
      rig.permissions.readiness = const BandAlertsReadiness(
        notificationListenerGranted: true,
        phoneStateGranted: true,
        postNotificationsGranted: true,
      );
      await rig.service.onAppResumed();
      expect(rig.state.readiness.postNotificationsGranted, isTrue);
      rig.permissions.readiness = const BandAlertsReadiness();

      await rig.service.onAppResumed();

      expect(rig.state.readiness.postNotificationsGranted, isFalse);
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
      expect(rig.enabledStored, isTrue);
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

    test('a sync pauses forwarding and alerts re-arm after it', () async {
      final rig = await _Rig.create(enabled: true);
      final runs = rig.init.runs.length;
      BandAlertsRuntime? runtimeDuringSync;

      final result = await rig.service.yieldFor(
        () => rig.band.withLink(BandSessionOp.sync, (_) async {
          runtimeDuringSync = rig.state.runtime;
          return 7;
        }),
      );

      expect(result, 7);
      expect(runtimeDuringSync, BandAlertsRuntime.busy);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
      expect(rig.init.runs.length, runs + 1);
      expect(calls, isNot(contains('stopForegroundService')));
    });

    test('a failed sync still re-arms alerts', () async {
      final rig = await _Rig.create(enabled: true);

      await expectLater(
        rig.service.yieldFor<void>(
          () => rig.band.withLink(
            BandSessionOp.sync,
            (_) async => throw StateError('fetch failed'),
          ),
        ),
        throwsStateError,
      );

      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
    });

    test('a ringing call keeps the strap from a sync that may wait', () async {
      final rig = await _Rig.create(enabled: true);
      expect(rig.service.canYieldNow, isTrue);

      events!.success({'type': 'call_ring', 'source': 'phone'});
      await settle();

      expect(rig.service.canYieldNow, isFalse);
    });

    test('alerts left on start after a sync on a cold start', () async {
      final rig = await _Rig.create(enabled: true, start: false);

      final op = await rig.service.yieldFor(
        () => rig.band.withLink(BandSessionOp.sync, (_) async => rig.activeOp),
      );
      await settle();

      expect(op, BandSessionOp.sync);
      expect(rig.init.runs, [true]);
      expect(rig.activeOp, BandSessionOp.bandAlerts);
      expect(rig.state.runtime, BandAlertsRuntime.forwarding);
    });

    test('with alerts off a sync runs alone', () async {
      final rig = await _Rig.create();

      final op = await rig.service.yieldFor(
        () => rig.band.withLink(BandSessionOp.sync, (_) async => rig.activeOp),
      );

      expect(op, BandSessionOp.sync);
      expect(rig.activeOp, BandSessionOp.none);
      expect(rig.init.runs, isEmpty);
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

  test('a saved app pattern reaches the other app patterns reader', () async {
    final rig = await _Rig.create();
    rig.service.appPatterns.start();
    final p = VibrationPattern.tryFrom(const [100, 200])!;
    await rig.service.appPatterns.setPattern('com.whatsapp', p);
    expect(rig.service.appPatterns.patterns.value['com.whatsapp'], p);
    expect(rig.service.appPatterns.patternFor('com.whatsapp'), p);
  });
}
