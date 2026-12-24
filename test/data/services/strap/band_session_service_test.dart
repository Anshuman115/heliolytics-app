import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

import '../../../support/memory_store.dart';
import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';
import '../../../support/memory_settings.dart';

class _FakeLink extends BandLink {
  _FakeLink() : super((_) {});
  bool ready = true;

  @override
  bool get isCommsReady => ready;

  @override
  Future<void> disconnect() async {
    ready = false;
    await super.disconnect();
  }
}

class _FakeSession extends BandSession {
  _FakeSession({this.failure});

  BandFailure? failure;
  int connects = 0;
  int? battery;
  Completer<void>? gate;
  _FakeLink? current;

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
    await gate?.future;
    final f = failure;
    if (f != null) return BandConnectFailed(f);
    return BandConnected(
      current = _FakeLink()..batteryPercent = battery,
    );
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

Future<(BandSessionService, _FakeSession)> _service({
  bool paired = true,
  BandFailure? failure,
  String mac = 'AA:BB:CC:DD:EE:FF',
  FakeBandRadio? radio,
}) async {
  radio ??= FakeBandRadio();
  final auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
  if (paired) {
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac(mac);
  }
  final session = _FakeSession(failure: failure);
  return (
    BandSessionService(
      session: session,
      auth: auth,
      radio: radio,
      scanner: FakeBandScanner(),
    ),
    session,
  );
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('two callers asking for the strap at once are serialised', () async {
    final (service, session) = await _service();
    session.gate = Completer<void>();

    final first = service.open(BandSessionOp.sync);
    expect(service.snapshot.value.activeOp, BandSessionOp.sync);
    final second = service.open(BandSessionOp.liveHr);
    await expectLater(
      second,
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.message,
          'message',
          'Wait for sync to finish before live HR',
        ),
      ),
    );
    expect(service.snapshot.value.activeOp, BandSessionOp.sync);

    session.gate!.complete();
    final lease = await first;
    expect(session.connects, 1);
    expect(service.snapshot.value.activeOp, BandSessionOp.sync);

    lease.release();
    expect(service.snapshot.value.activeOp, BandSessionOp.none);
    final next = await service.open(BandSessionOp.liveHr);
    expect(identical(next.link, lease.link), isTrue);
    expect(session.connects, 1);
  });

  test('concurrent withLink calls are serialised', () async {
    final (service, _) = await _service();
    final parked = Completer<void>();
    var secondRan = false;

    final first = service.withLink(
      BandSessionOp.strapConfig,
      (_) => parked.future,
    );
    final second = service.withLink(BandSessionOp.strapConfig, (_) async {
      secondRan = true;
    });
    await expectLater(
      second,
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.message,
          'message',
          'Wait for the current strap health settings operation to finish',
        ),
      ),
    );
    expect(secondRan, isFalse);

    parked.complete();
    await first;
    expect(service.snapshot.value.activeOp, BandSessionOp.none);
  });

  group('waitWhileHeldBy', () {
    test('returns at once when another operation holds the strap', () async {
      final (service, session) = await _service();
      session.gate = Completer<void>();
      final held = service.open(BandSessionOp.sync);
      expect(service.snapshot.value.activeOp, BandSessionOp.sync);

      var done = false;
      unawaited(
        service.waitWhileHeldBy(BandSessionOp.strapConfig).then((_) {
          done = true;
        }),
      );
      await _settle();
      expect(done, isTrue);

      session.gate!.complete();
      (await held).release();
    });

    test('completes when the held lease is released', () async {
      final (service, _) = await _service();
      final parked = Completer<void>();
      final held = service.withLink(
        BandSessionOp.strapConfig,
        (_) => parked.future,
      );
      expect(service.snapshot.value.activeOp, BandSessionOp.strapConfig);

      var done = false;
      unawaited(
        service.waitWhileHeldBy(BandSessionOp.strapConfig).then((_) {
          done = true;
        }),
      );
      await _settle();
      expect(done, isFalse);

      parked.complete();
      await held;
      await _settle();
      expect(done, isTrue);
      expect(service.snapshot.value.activeOp, BandSessionOp.none);
    });

    test('completes at the timeout when the lease is never released', () {
      fakeAsync((async) {
        late BandSessionService service;
        var done = false;
        _service().then((pair) {
          service = pair.$1;
        });
        async.flushMicrotasks();
        // The lock is taken directly, so no connect is needed to start the
        // wait.
        service.snapshot.value = service.snapshot.value.copyWith(
          activeOp: BandSessionOp.strapConfig,
        );
        service
            .waitWhileHeldBy(
              BandSessionOp.strapConfig,
              timeout: const Duration(seconds: 30),
            )
            .then((_) {
              done = true;
            });
        async.elapse(const Duration(seconds: 29));
        expect(done, isFalse);
        async.elapse(const Duration(seconds: 1));
        expect(done, isTrue);
      });
    });
  });

  test('concurrent connect requests share one connection', () async {
    final (service, session) = await _service();
    session.gate = Completer<void>();

    final resumed = service.onAppResumed();
    final lease = service.open(BandSessionOp.sync);
    await _settle();
    session.gate!.complete();
    await resumed;
    await lease;

    expect(session.connects, 1);
    expect(service.snapshot.value.linkState, BandLinkState.connected);
  });

  test('band alerts lets a test vibration share the link', () async {
    final (service, _) = await _service();
    final alerts = await service.open(BandSessionOp.bandAlerts);

    await service.withLink(BandSessionOp.motorProof, (link) async {
      expect(identical(link, alerts.link), isTrue);
    });

    expect(service.snapshot.value.activeOp, BandSessionOp.bandAlerts);
  });

  test('short operations share the alerts link one at a time', () async {
    final (service, _) = await _service();
    await service.open(BandSessionOp.bandAlerts);
    final gate = Completer<void>();
    final order = <String>[];

    final settings = service.withLink(BandSessionOp.strapConfig, (link) async {
      order.add('settings starts');
      await gate.future;
      order.add('settings ends');
    });
    final alarms = service.withLink(BandSessionOp.alarms, (link) async {
      order.add('alarms');
    });
    await _settle();
    expect(order, ['settings starts']);

    gate.complete();
    await Future.wait([settings, alarms]);

    expect(order, ['settings starts', 'settings ends', 'alarms']);
    expect(service.snapshot.value.activeOp, BandSessionOp.bandAlerts);
  });

  test('a sync waits for the shared operation alerts let in', () async {
    final (service, _) = await _service();
    final alerts = await service.open(BandSessionOp.bandAlerts);
    final shared = await service.open(BandSessionOp.alarms);
    alerts.release();

    var syncing = false;
    final sync = service.open(BandSessionOp.sync).then((_) => syncing = true);
    await _settle();
    expect(syncing, isFalse);

    shared.release();
    await sync;
    expect(syncing, isTrue);
  });

  test('connectStrap says what holds the strap, else connects', () async {
    final (service, session) = await _service();
    final sync = await service.open(BandSessionOp.sync);

    final busy = await service.connectStrap();
    expect(busy?.heldBy, BandSessionOp.sync);
    expect(busy?.failure, isNull);

    sync.release();
    expect(await service.connectStrap(), isNull);
    expect(service.snapshot.value.isConnected, isTrue);
    expect(service.snapshot.value.activeOp, BandSessionOp.none);

    await service.disconnect();
    session.failure = BandFailure.unreachable;
    expect(
      (await service.connectStrap())?.failure,
      BandFailure.unreachable,
    );
  });

  for (final aloneFirst in [true, false]) {
    final order = aloneFirst ? 'live HR first' : 'alerts first';
    test('live HR and alerts share the link, $order', () async {
      final (service, session) = await _service();
      final ops = [BandSessionOp.liveHr, BandSessionOp.bandAlerts];
      final leases = {
        for (final op in aloneFirst ? ops : ops.reversed)
          op: await service.open(op),
      };
      expect(session.connects, 1);
      expect(service.snapshot.value.activeOp, BandSessionOp.bandAlerts);
      expect(service.snapshot.value.liveHr, isTrue);

      // Short operations keep working beside live HR.
      await service.withLink(BandSessionOp.strapConfig, (_) async {});

      Matcher refusal = throwsA(
        isA<BandUnavailable>()
            .having((e) => e.heldBy, 'heldBy', BandSessionOp.liveHr)
            .having((e) => e.message, 'message', 'Stop live HR before syncing'),
      );
      await expectLater(service.open(BandSessionOp.sync), refusal);

      // Stopping one leaves the other.
      leases[BandSessionOp.bandAlerts]!.release();
      expect(service.snapshot.value.liveHr, isTrue);
      expect(service.snapshot.value.isConnected, isTrue);
      await expectLater(service.open(BandSessionOp.sync), refusal);

      leases[BandSessionOp.liveHr]!.release();
      (await service.open(BandSessionOp.sync)).release();
    });
  }

  test('a pause keeps the link live HR is using', () async {
    final (service, _) = await _service();
    await service.open(BandSessionOp.liveHr);

    await service.onAppPaused();

    expect(service.snapshot.value.isConnected, isTrue);
  });

  test('a test vibration is refused while sync holds the strap', () async {
    final (service, _) = await _service();
    await service.open(BandSessionOp.sync);

    await expectLater(
      service.open(BandSessionOp.motorProof),
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.message,
          'message',
          'Wait for sync to finish',
        ),
      ),
    );
  });

  test('onLost reaches a held lease once and keeps the lock', () async {
    final (service, session) = await _service();
    final lease = await service.open(BandSessionOp.bandAlerts);
    var lost = 0;
    lease.onLost(() => lost++);

    await session.link!.disconnect();
    await _settle();

    expect(lost, 1);
    expect(service.snapshot.value.linkState, BandLinkState.error);
    expect(
      service.snapshot.value.errorMessage,
      'Strap disconnected. Open the app to reconnect.',
    );
    expect(service.snapshot.value.activeOp, BandSessionOp.bandAlerts);
  });

  test('onLost does not reach a released lease', () async {
    final (service, session) = await _service();
    final lease = await service.open(BandSessionOp.bandAlerts);
    var lost = 0;
    lease.onLost(() => lost++);
    lease.release();

    await session.link!.disconnect();
    await _settle();

    expect(lost, 0);
  });

  test('a session-initiated disconnect is not a lost link', () async {
    final (service, _) = await _service();
    await service.open(BandSessionOp.sync);

    final states = <BandLinkState>[];
    service.snapshot.listen((s) => states.add(s.linkState));
    await service.disconnect();
    await _settle();
    expect(states, [BandLinkState.disconnected]);

    expect(service.snapshot.value.linkState, BandLinkState.disconnected);
    expect(service.snapshot.value.errorMessage, isNull);
  });

  test('a failed connect releases the lock and reports why', () async {
    final (service, _) = await _service(failure: BandFailure.unreachable);

    await expectLater(
      service.open(BandSessionOp.sync),
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.message,
          'message',
          'Could not connect. Close the Zepp app if it is open, then retry.',
        ),
      ),
    );

    expect(service.snapshot.value.activeOp, BandSessionOp.none);
    expect(service.snapshot.value.linkState, BandLinkState.error);
  });

  test('connecting without a paired strap fails', () async {
    final (service, _) = await _service(paired: false);

    await expectLater(
      service.open(BandSessionOp.sync),
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.message,
          'message',
          'No strap paired',
        ),
      ),
    );
    expect(service.snapshot.value.activeOp, BandSessionOp.none);
  });

  test('pause keeps a held link and drops an idle one', () async {
    final (service, _) = await _service();
    final lease = await service.open(BandSessionOp.sync);

    await service.onAppPaused();
    expect(service.snapshot.value.linkState, BandLinkState.connected);

    lease.release();
    await service.onAppPaused();
    expect(service.snapshot.value.linkState, BandLinkState.disconnected);
  });

  const messages = {
    BandFailure.unreachable:
        'Could not connect. Close the Zepp app if it is open, then retry.',
    BandFailure.keyRejected:
        'The strap rejected the auth key. Enter the key again.',
    BandFailure.workoutRunning:
        'Stop the workout on the strap, then retry.',
    BandFailure.protocol:
        'The strap did not answer as expected. Retry, or pair again if it keeps failing.',
    BandFailure.interrupted: 'Strap connection was interrupted. Retry.',
  };
  for (final entry in messages.entries) {
    test('${entry.key.name} reaches the exception and the snapshot', () async {
      final (service, _) = await _service(failure: entry.key);

      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(
          isA<BandUnavailable>()
              .having((e) => e.message, 'message', entry.value)
              .having((e) => e.failure, 'failure', entry.key),
        ),
      );

      final state = service.snapshot.value;
      expect(state.failure, entry.key);
      expect(state.errorMessage, entry.value);
      expect(state.linkState, BandLinkState.error);
      expect(state.activeOp, BandSessionOp.none);
    });
  }

  test('an unpaired strap reports notPaired', () async {
    final (service, _) = await _service(paired: false);

    await expectLater(
      service.open(BandSessionOp.sync),
      throwsA(
        isA<BandUnavailable>().having(
          (e) => e.failure,
          'failure',
          BandFailure.notPaired,
        ),
      ),
    );
    expect(service.snapshot.value.failure, BandFailure.notPaired);
  });

  test('an invalid saved address makes no transport call', () async {
    final (service, session) = await _service(mac: 'AA:BB');

    await expectLater(
      service.open(BandSessionOp.sync),
      throwsA(
        isA<BandUnavailable>()
            .having((e) => e.failure, 'failure', BandFailure.invalidAddress)
            .having(
              (e) => e.message,
              'message',
              'The saved strap address is not valid. Pair the strap again.',
            ),
      ),
    );
    expect(session.connects, 0);
    expect(service.snapshot.value.failure, BandFailure.invalidAddress);
  });

  test('an unexpected loss sets linkLost', () async {
    final (service, session) = await _service();
    await service.open(BandSessionOp.bandAlerts);

    await session.link!.disconnect();
    await _settle();

    expect(service.snapshot.value.failure, BandFailure.linkLost);
  });

  test('an explicit disconnect after a failure clears it', () async {
    final (service, _) = await _service(failure: BandFailure.keyRejected);
    await expectLater(
      service.open(BandSessionOp.sync),
      throwsA(isA<BandUnavailable>()),
    );

    await service.disconnect();

    expect(service.snapshot.value.failure, isNull);
    expect(service.snapshot.value.errorMessage, isNull);
  });

  test('a failed shared admission does not release the holder', () async {
    final (service, session) = await _service();
    await service.open(BandSessionOp.bandAlerts);
    await session.link!.disconnect();
    await _settle();
    session.failure = BandFailure.unreachable;

    await expectLater(
      service.open(BandSessionOp.motorProof),
      throwsA(isA<BandUnavailable>()),
    );

    expect(service.snapshot.value.activeOp, BandSessionOp.bandAlerts);
  });

  group('radio check before connecting', () {
    const cases = {
      BandRadioState.off: BandFailure.bluetoothOff,
      BandRadioState.permissionMissing: BandFailure.permissionMissing,
    };
    for (final entry in cases.entries) {
      test('${entry.key.name} fails before any transport call', () async {
        final radio = FakeBandRadio(entry.key);
        final (service, session) = await _service(radio: radio);

        await expectLater(
          service.open(BandSessionOp.sync),
          throwsA(
            isA<BandUnavailable>().having(
              (e) => e.failure,
              'failure',
              entry.value,
            ),
          ),
        );
        expect(session.connects, 0);
        expect(service.snapshot.value.failure, entry.value);
        expect(service.snapshot.value.activeOp, BandSessionOp.none);

        radio.state = BandRadioState.ready;
        await service.open(BandSessionOp.sync);
        expect(session.connects, 1);
      });
    }

    test('resume with Bluetooth off makes no transport call', () async {
      final (service, session) = await _service(
        radio: FakeBandRadio(BandRadioState.off),
      );

      await service.onAppResumed();

      expect(session.connects, 0);
      expect(service.snapshot.value.failure, BandFailure.bluetoothOff);
    });

    test('a ready bound link is reused without a radio check', () async {
      final radio = FakeBandRadio();
      final (service, session) = await _service(radio: radio);
      (await service.open(BandSessionOp.sync)).release();
      expect(radio.checks, 1);

      await service.open(BandSessionOp.sync);

      expect(session.connects, 1);
      expect(radio.checks, 1);
    });
  });

  group('Bluetooth-on wait and the key-rejection hold', () {
    test('a ready event connects exactly once', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, session) = await _service(radio: radio);
      await service.onAppResumed();
      expect(session.connects, 0);

      radio.emit(BandRadioState.ready);
      await _settle();
      expect(session.connects, 1);
      expect(service.snapshot.value.linkState, BandLinkState.connected);

      radio.emit(BandRadioState.ready);
      await _settle();
      expect(session.connects, 1);
    });

    test('two off failures arm one wait', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, session) = await _service(radio: radio);

      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      expect(radio.listeners, 1);

      radio.emit(BandRadioState.ready);
      await _settle();
      expect(session.connects, 1);
    });

    test('disconnect cancels the wait', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, session) = await _service(radio: radio);
      await service.onAppResumed();
      expect(radio.listeners, 1);

      await service.disconnect();
      radio.emit(BandRadioState.ready);
      await _settle();

      expect(session.connects, 0);
      expect(radio.listeners, 0);
    });

    test('pause cancels the wait', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, session) = await _service(radio: radio);
      await service.onAppResumed();
      expect(radio.listeners, 1);

      await service.onAppPaused();
      radio.emit(BandRadioState.ready);
      await _settle();

      expect(session.connects, 0);
      expect(radio.listeners, 0);
    });

    test('a rejected key blocks automatic connects only', () async {
      final radio = FakeBandRadio();
      final (service, session) = await _service(
        failure: BandFailure.keyRejected,
        radio: radio,
      );

      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      expect(service.automaticConnectBlocked, isTrue);
      expect(session.connects, 1);

      await service.onAppResumed();
      expect(session.connects, 1);

      radio.emit(BandRadioState.ready);
      await _settle();
      expect(session.connects, 1);

      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      expect(session.connects, 2);

      session.failure = null;
      await service.pairingChanged();
      expect(service.automaticConnectBlocked, isFalse);

      await service.onAppResumed();
      expect(session.connects, 3);
      expect(service.snapshot.value.linkState, BandLinkState.connected);
    });

    test('the hold stops the armed Bluetooth-on wait', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, session) = await _service(radio: radio);
      await service.onAppResumed();
      expect(radio.listeners, 1);

      radio.state = BandRadioState.ready;
      session.failure = BandFailure.keyRejected;
      await expectLater(
        service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      expect(service.automaticConnectBlocked, isTrue);
      final connects = session.connects;

      radio.emit(BandRadioState.ready);
      await _settle();

      expect(session.connects, connects);
      expect(radio.listeners, 0);
    });
  });

  group('one current attempt (real transport, fake links)', () {
    test('delayed connect then disconnect never ends connected', () async {
      final rig = await _Rig.create(auto: false);
      final states = <BandLinkState>[];
      rig.service.snapshot.listen((s) => states.add(s.linkState));

      final opened = rig.service.open(BandSessionOp.sync);
      final outcome = expectLater(
        opened,
        throwsA(
          isA<BandUnavailable>().having(
            (e) => e.failure,
            'failure',
            BandFailure.interrupted,
          ),
        ),
      );
      await _settle();
      await rig.service.disconnect();
      rig.links[0].result.complete(null);
      await outcome;
      await _settle();

      expect(states, isNot(contains(BandLinkState.connected)));
      expect(rig.service.snapshot.value.linkState, BandLinkState.disconnected);
      expect(rig.service.snapshot.value.activeOp, BandSessionOp.none);
      expect(rig.probe.live, 0);
    });

    test('resume, pause, resume ends connected from the second attempt', () async {
      final rig = await _Rig.create(auto: false);

      final first = rig.service.onAppResumed();
      await _settle();
      await rig.service.onAppPaused();
      final second = rig.service.onAppResumed();
      await _settle();
      rig.links[0].result.complete(null);
      await first;
      await _settle();
      expect(rig.links, hasLength(2));
      rig.links[1].result.complete(null);
      await second;

      expect(rig.service.snapshot.value.linkState, BandLinkState.connected);
      expect(rig.session.link, same(rig.links[1]));
      expect(rig.links[0].disconnects, greaterThan(0));
      expect(rig.probe.maxLive, 1);
    });

    test('a changed strap address gets a new link and drops the old one', () async {
      final rig = await _Rig.create();
      (await rig.service.open(BandSessionOp.sync)).release();
      await rig.auth.saveMac('11:22:33:44:55:66');

      final lease = await rig.service.open(BandSessionOp.sync);

      expect(rig.links, hasLength(2));
      expect(rig.links[1].mac, '11:22:33:44:55:66');
      expect(lease.link, same(rig.links[1]));
      expect(rig.links[0].disconnects, greaterThan(0));
      expect(rig.probe.maxLive, 1);
    });

    test('a changed auth key also reconnects', () async {
      final rig = await _Rig.create();
      (await rig.service.open(BandSessionOp.sync)).release();
      await rig.auth.save('ffffffffffffffffffffffffffffffff');

      await rig.service.open(BandSessionOp.sync);

      expect(rig.links, hasLength(2));
      expect(rig.probe.maxLive, 1);
    });

    test('pairingChanged reaches a holder and disconnects', () async {
      final rig = await _Rig.create();
      final lease = await rig.service.open(BandSessionOp.bandAlerts);
      var lost = 0;
      lease.onLost(() => lost++);

      await rig.service.pairingChanged();
      await _settle();

      expect(lost, 1);
      expect(rig.service.snapshot.value.linkState, BandLinkState.disconnected);
      expect(rig.probe.live, 0);
    });

    test('dispose while connecting publishes nothing and drops the link', () async {
      final rig = await _Rig.create(auto: false);
      final opened = rig.service.open(BandSessionOp.sync);
      final outcome = expectLater(opened, throwsA(isA<BandUnavailable>()));
      await _settle();

      var emissions = 0;
      rig.service.snapshot.listen((_) => emissions++);
      rig.service.onDelete();
      rig.links[0].result.complete(null);
      await outcome;
      await _settle();

      expect(emissions, 0);
      expect(rig.links[0].disconnects, greaterThan(0));
      expect(rig.probe.live, 0);
    });

    test('a late drop of a replaced link leaves the new link connected', () async {
      final rig = await _Rig.create();
      rig.completeLostOnDisconnect = false;
      (await rig.service.open(BandSessionOp.sync)).release();
      await rig.auth.saveMac('11:22:33:44:55:66');
      await rig.service.open(BandSessionOp.sync);

      rig.links[0].lostCompleter.complete();
      await _settle();

      expect(rig.service.snapshot.value.linkState, BandLinkState.connected);
      expect(rig.service.snapshot.value.failure, isNull);
    });

    test('a link that is not ready after auth fails and frees the lock', () async {
      final rig = await _Rig.create(ready: false);

      await expectLater(
        rig.service.open(BandSessionOp.sync),
        throwsA(
          isA<BandUnavailable>().having(
            (e) => e.failure,
            'failure',
            BandFailure.unreachable,
          ),
        ),
      );

      expect(rig.service.snapshot.value.activeOp, BandSessionOp.none);
      expect(rig.probe.live, 0);
    });
  });

  group('the attempt phase clears when the attempt ends', () {
    late _Rig rig;
    BandConnectPhase? phase() => rig.service.connectPhase.value;

    setUp(() async => rig = await _Rig.create(auto: false));

    test('on success, and it stays clear when the link is lost', () async {
      final opened = rig.service.open(BandSessionOp.sync);
      await _settle();
      expect(phase(), BandConnectPhase.connecting);

      rig.links.single.result.complete(null);
      (await opened).release();
      expect(phase(), isNull);

      rig.links.single.lostCompleter.complete();
      await _settle();
      expect(rig.service.snapshot.value.failure, BandFailure.linkLost);
      expect(phase(), isNull);
    });

    test('on failure', () async {
      final opened = expectLater(
        rig.service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      await _settle();
      rig.links[0].result.complete(BandFailure.unreachable);
      await _settle();
      expect(phase(), BandConnectPhase.retrying);
      rig.links[1].result.complete(BandFailure.unreachable);
      await opened;
      expect(phase(), isNull);
    });

    test('at once on a disconnect', () async {
      final opened = expectLater(
        rig.service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      await _settle();
      final disconnected = rig.service.disconnect();
      expect(phase(), isNull);

      rig.links.single.result.complete(null);
      await disconnected;
      await opened;
      expect(phase(), isNull);
    });
  });

  test('a cold start leaves a strap the owner disconnected alone', () async {
    await testSettings.set(strapConnectHoldStorageKey, true);
    final (service, session) = await _service();

    await service.onAppResumed();
    await expectLater(
      service.open(BandSessionOp.liveHr),
      throwsA(isA<BandUnavailable>()),
    );
    expect(await service.waitForStrap((_) {}), isFalse);
    expect(service.disconnectedByOwner, isTrue);
    expect(session.connects, 0);

    expect(await service.connectStrap(), isNull);
    expect(service.disconnectedByOwner, isFalse);
    expect(session.connects, 1);
  });

  test('a cold start connects when nothing holds the strap', () async {
    final (service, session) = await _service();

    await service.onAppResumed();

    expect(session.connects, 1);
  });

  test('a stale attempt does not clear the phase of a newer one', () async {

    final (service, session) = await _service();
    final firstGate = session.gate = Completer<void>();
    final first = service.onAppResumed();
    await _settle();
    await service.disconnect();

    final secondGate = session.gate = Completer<void>();
    service.endOwnerHold();
    final second = service.onAppResumed();
    await _settle();
    expect(session.connects, 2);
    session.onPhase!(BandConnectPhase.authenticating);

    firstGate.complete();
    await first;
    await _settle();
    expect(service.connectPhase.value, BandConnectPhase.authenticating);

    secondGate.complete();
    await second;
    expect(service.connectPhase.value, isNull);
  });

  group('waitForStrap (real transport, fake links)', () {
    late _Rig rig;
    late List<String> log;
    bool? ended;

    BandSessionSnapshot state() => rig.service.snapshot.value;

    Future<void> startWait() async {
      unawaited(
        rig.service.waitForStrap(log.add).then((back) => ended = back),
      );
      await _settle();
    }

    /// The strap comes back for the newest link; [failure] ends its setup.
    Future<void> strapReturns([BandFailure? failure]) async {
      rig.links.last
        ..comeInRange()
        ..result.complete(failure);
      await _settle();
      await _settle();
    }

    setUp(() async {
      rig = await _Rig.create(auto: false);
      log = [];
      ended = null;
    });

    test('shows no attempt until the strap is back, then connects', () async {
      await startWait();
      expect(rig.links.single.lowPower, isTrue);
      expect(state().isConnecting, isFalse);
      expect(rig.service.connectPhase.value, isNull);

      rig.links.single.comeInRange();
      await _settle();
      expect(state().isConnecting, isTrue);
      expect(rig.service.connectPhase.value, BandConnectPhase.connecting);

      rig.links.single.result.complete(null);
      await _settle();
      await _settle();
      expect(ended, isTrue);
      expect(state().isConnected, isTrue);
      expect(rig.service.connectPhase.value, isNull);
      expect(rig.links, hasLength(1));
      expect(log.first, 'strap wait started');
      expect(log, contains('strap handshake ok'));
      expect(log, contains(startsWith('strap returned after')));
      expect(log.last, contains('in total'));
    });

    test('with the background link on, leaving the app keeps waiting for a '
        'strap that is away', () async {
      rig.service.keepLinkedInBackground = true;

      await rig.service.onAppPaused();
      await _settle();
      expect(rig.links.single.lowPower, isTrue);
      await strapReturns();

      expect(state().isConnected, isTrue);
    });

    test('with it on, a link that drops in the background is waited for, and '
        'without it the link closes', () async {
      for (final keep in [true, false]) {
        rig = await _Rig.create(auto: false);
        rig.service.keepLinkedInBackground = keep;
        final connected = rig.service.connectStrap();
        await _settle();
        rig.links.single.result.complete(null);
        await connected;

        await rig.service.onAppPaused();
        await _settle();
        if (!keep) {
          expect(rig.links.single.disconnects, 1);
          continue;
        }
        expect(rig.links.single.disconnects, 0);
        rig.links.single.drop();
        await _settle();
        await _settle();

        expect(rig.links.last.lowPower, isTrue);
      }
    });

    test('the owner\'s disconnect beats the background link and is kept until '
        'a connect', () async {
      rig.service.keepLinkedInBackground = true;

      await rig.service.disconnect();
      await rig.service.onAppPaused();
      await _settle();

      expect(rig.links, isEmpty);
      expect(await rig.auth.isConnectHeld(), isTrue);

      final connected = rig.service.connectStrap();
      await _settle();
      rig.links.single.result.complete(null);
      await connected;

      expect(await rig.auth.isConnectHeld(), isFalse);
    });

    test('a rejected key is not the owner\'s disconnect', () async {
      await startWait();
      await strapReturns(BandFailure.keyRejected);

      expect(rig.service.disconnectedByOwner, isFalse);
    });

    test('a rejected key is kept as a hold', () async {
      await startWait();
      await strapReturns(BandFailure.keyRejected);

      expect(await rig.auth.isConnectHeld(), isTrue);
    });

    test('an operation takes the strap; the wait ends after it', () async {
      await startWait();
      final opened = rig.service.open(BandSessionOp.sync);
      await _settle();
      expect(rig.links.first.disconnects, greaterThan(0));
      expect(rig.links, hasLength(2));
      expect(rig.links.last.lowPower, isFalse);

      rig.links.last.result.complete(null);
      final lease = await opened;
      await _settle();
      expect(ended, isNull);

      lease.release();
      await _settle();
      expect(ended, isTrue);
      expect(rig.links, hasLength(2));
      expect(rig.probe.maxLive, 1);
    });

    test('an operation that finds no strap leaves the wait on', () async {
      await startWait();
      final opened = expectLater(
        rig.service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      await _settle();
      rig.links[1].result.complete(BandFailure.unreachable);
      await _settle();
      rig.links[2].result.complete(BandFailure.unreachable);
      await opened;
      await _settle();

      expect(rig.links, hasLength(4));
      expect(rig.links.last.lowPower, isTrue);
      expect(ended, isNull);
      expect(rig.probe.maxLive, 1);
    });

    test('a failed handshake is retried once, then holds until a resume '
        'connects', () async {
      await startWait();
      await strapReturns(BandFailure.protocol);
      expect(rig.links, hasLength(2));
      await strapReturns(BandFailure.protocol);
      for (var i = 0; i < 20; i++) {
        await _settle();
      }
      expect(rig.links, hasLength(2));
      expect(rig.probe.live, 0);
      expect(state().failure, BandFailure.protocol);
      expect(rig.service.connectPhase.value, isNull);
      expect(ended, isNull);

      final resumed = rig.service.onAppResumed();
      await _settle();
      expect(rig.links, hasLength(3));
      expect(rig.links.last.lowPower, isFalse);
      rig.links.last.result.complete(null);
      await resumed;
      await _settle();
      expect(ended, isTrue);
    });

    test('a sync whose handshake fails in range does not re-arm', () async {
      await startWait();
      final opened = expectLater(
        rig.service.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      for (var i = 1; i <= 2; i++) {
        await _settle();
        rig.links[i]
          ..strapAnswered = true
          ..result.complete(BandFailure.protocol);
      }
      await opened;
      await _settle();
      expect(rig.links, hasLength(3));
      expect(ended, isNull);
    });

    test('a rejected key ends it', () async {
      await startWait();
      await strapReturns(BandFailure.keyRejected);
      expect(ended, isFalse);
      expect(rig.links, hasLength(1));
      expect(rig.service.automaticConnectBlocked, isTrue);
      expect(rig.service.canWaitForStrap, isFalse);
    });

    test('pause keeps it, and stopping it ends the connect', () async {
      await startWait();
      await rig.service.onAppPaused();
      expect(rig.probe.live, 1);
      expect(ended, isNull);

      await rig.service.stopWaitingForStrap();
      await _settle();
      expect(ended, isFalse);
      expect(rig.probe.live, 0);
      expect(rig.links, hasLength(1));
    });

    test('an owner disconnect ends it until the next connect', () async {
      await startWait();
      await rig.service.disconnect();
      await _settle();
      expect(ended, isFalse);
      expect(rig.probe.live, 0);
      expect(rig.links, hasLength(1));
      expect(await rig.service.waitForStrap(log.add), isFalse);
    });

    test('closing the service ends it', () async {
      await startWait();
      rig.service.onDelete();
      await _settle();
      expect(ended, isFalse);
      expect(rig.probe.live, 0);
      expect(rig.radio.listeners, 0);
    });

    test('Bluetooth off drops the connect; on arms it once', () async {
      await startWait();
      rig.radio.emit(BandRadioState.off);
      await _settle();
      expect(rig.probe.live, 0);

      rig.radio
        ..emit(BandRadioState.ready)
        ..emit(BandRadioState.ready);
      await _settle();
      expect(rig.links, hasLength(2));
      expect(rig.links.last.lowPower, isTrue);
      expect(ended, isNull);
    });

    test('Bluetooth already off is waited for', () async {
      rig.radio.state = BandRadioState.off;
      await startWait();
      expect(rig.links, isEmpty);
      rig.radio.emit(BandRadioState.ready);
      await _settle();
      expect(rig.links.single.lowPower, isTrue);
    });

    test('a discovery window has the air to itself', () async {
      await startWait();
      final window = rig.service.startScan(window: const Duration(seconds: 15));
      await _settle();
      expect(rig.probe.live, 0);
      expect(rig.links, hasLength(1));

      rig.scanner.closeWindow();
      await window;
      await _settle();
      expect(rig.links, hasLength(2));
      expect(rig.links.last.lowPower, isTrue);
    });
  });

  group('forget', () {
    test('disconnects, forgets the saved strap, then reports the pairing '
        'change', () async {
      final log = <String>[];
      final session = _LoggingSession(log);
      final auth = _LoggingAuth(log, MemoryStore());
      await auth.save('0102030405060708090a0b0c0d0e0f10');
      await auth.saveMac('AA:BB:CC:DD:EE:FF');
      await auth.saveName('HELIO');
      final service = BandSessionService(
        session: session,
        auth: auth,
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      );
      (await service.open(BandSessionOp.sync)).release();
      log.clear();

      await service.forget();

      // pairingChanged drops the link a second time, after the auth forget.
      expect(log, ['disconnect', 'auth.forget', 'disconnect']);
      expect(await service.savedStrapMac(), isNull);
      expect(await service.savedStrapName(), isNull);
      expect(await auth.read(), isNull);
      expect(service.snapshot.value.linkState, BandLinkState.disconnected);
    });
  });

  group('setup Bluetooth state', () {
    test('reads the adapter without the permission check', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, _) = await _service(radio: radio);

      expect(await service.bluetoothState(), BandRadioState.off);
      expect(radio.adapterChecks, 1);
      expect(radio.checks, 0);
    });

    test('forwards adapter changes to the setup screen', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, _) = await _service(radio: radio);
      final states = <BandRadioState>[];
      final sub = service.bluetoothChanges.listen(states.add);
      addTearDown(sub.cancel);

      radio.emit(BandRadioState.ready);
      await _settle();
      radio.emit(BandRadioState.off);
      await _settle();

      expect(states, [BandRadioState.ready, BandRadioState.off]);
    });

    test('turning Bluetooth on goes through the radio', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final (service, _) = await _service(radio: radio);

      await service.turnBluetoothOn();

      expect(radio.turnOns, 1);
    });
  });

  group('setup scan', () {
    test('runs one window and forwards its hits', () async {
      final scanner = FakeBandScanner();
      final service = BandSessionService(
        session: _FakeSession(),
        auth: AuthKeyStorage(store: MemoryStore(), settings: testSettings),
        radio: FakeBandRadio(),
        scanner: scanner,
      );
      final seen = <List<BandScanHit>>[];
      final sub = service.scanResults.listen(seen.add);

      final window = service.startScan(window: const Duration(seconds: 15));
      expect(scanner.windows, [const Duration(seconds: 15)]);
      scanner.emit([
        const BandScanHit(id: 'AA:BB:CC:DD:EE:FF', name: 'Helio Strap', rssi: -48),
      ]);
      await _settle();
      scanner.closeWindow();
      await window;

      expect(seen.single.single.name, 'Helio Strap');
      await service.stopScan();
      expect(scanner.stops, 1);
      await sub.cancel();
    });

    test('saving the picked strap stores address and name', () async {
      final store = MemoryStore();
      final auth = AuthKeyStorage(store: store, settings: testSettings);
      final service = BandSessionService(
        session: _FakeSession(),
        auth: auth,
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      );

      await service.pairWith('aa:bb:cc:dd:ee:ff', name: 'Helio Strap');

      expect(await service.savedStrapMac(), 'AA:BB:CC:DD:EE:FF');
      expect(await service.savedStrapName(), 'Helio Strap');
      expect(await auth.isSetupPending(), isTrue);
      expect(service.snapshot.value.linkState, BandLinkState.disconnected);
    });

    test('the saved battery reads through the service', () async {
      final auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
      await auth.saveBattery(84);
      final service = BandSessionService(
        session: _FakeSession(),
        auth: auth,
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      );

      expect(await service.savedBattery(), 84);
    });

    test('a connect read saves the battery level', () async {
      final (service, session) = await _service();
      session.battery = 64;

      final lease = await service.open(BandSessionOp.sync);

      expect(await service.savedBattery(), 64);
      lease.release();
    });

    test('a connect with no battery level saves none', () async {
      final (service, session) = await _service();

      final lease = await service.open(BandSessionOp.sync);

      expect(await service.savedBattery(), isNull);
      lease.release();
    });

    test('the attempt phase is published on the service', () async {
      final session = _FakeSession();
      final service = BandSessionService(
        session: session,
        auth: AuthKeyStorage(store: MemoryStore(), settings: testSettings),
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      );

      session.onPhase!(BandConnectPhase.authenticating);
      expect(service.connectPhase.value, BandConnectPhase.authenticating);

      session.onPhase!(BandConnectPhase.retrying);
      expect(service.connectPhase.value, BandConnectPhase.retrying);
    });
  });
}

class _LoggingSession extends _FakeSession {
  _LoggingSession(this.log);

  final List<String> log;

  @override
  Future<void> disconnect() async {
    log.add('disconnect');
    await super.disconnect();
  }
}

class _LoggingAuth extends AuthKeyStorage {
  _LoggingAuth(this.log, MemoryStore store)
    : super(store: store, settings: testSettings);

  final List<String> log;

  @override
  Future<void> forget() async {
    log.add('auth.forget');
    await super.forget();
  }
}

class _Probe {
  int live = 0;
  int maxLive = 0;
}

class _RigLink extends BandLink {
  _RigLink(this.rig) : super((_) {});

  final _Rig rig;
  final result = Completer<BandFailure?>();
  final lostCompleter = Completer<void>();
  String? mac;
  int disconnects = 0;
  bool _live = false;
  bool lowPower = false;
  final _inRange = Completer<void>();

  @override
  bool strapAnswered = false;

  void comeInRange() {
    strapAnswered = true;
    _inRange.complete();
  }

  void drop() {
    _live = false;
    rig.probe.live--;
    lostCompleter.complete();
  }

  @override
  bool get isCommsReady => rig.ready && _live;

  @override
  Future<void> get lost => lostCompleter.future;

  @override
  Future<BandFailure?> connectAndAuth({
    required String mac,
    required Uint8List authKey,
  }) {
    this.mac = mac;
    _live = true;
    rig.probe.live++;
    if (rig.probe.live > rig.probe.maxLive) {
      rig.probe.maxLive = rig.probe.live;
    }
    if (rig.auto) result.complete(null);
    lowPower = onInRange != null;
    return lowPower ? _whenInRange() : result.future;
  }

  Future<BandFailure?> _whenInRange() async {
    await Future.any([_inRange.future, lost]);
    if (lostCompleter.isCompleted) return BandFailure.interrupted;
    onInRange!();
    return result.future;
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    if (_live) {
      _live = false;
      rig.probe.live--;
    }
    if (rig.completeLostOnDisconnect && !lostCompleter.isCompleted) {
      lostCompleter.complete();
    }
  }
}

class _Rig {
  _Rig._(this.auto, this.ready);

  final bool auto;
  final bool ready;
  bool completeLostOnDisconnect = true;
  final probe = _Probe();
  final links = <_RigLink>[];
  late final BandSession session;
  late final BandSessionService service;
  late final AuthKeyStorage auth;
  final radio = FakeBandRadio();
  final scanner = FakeBandScanner();

  static Future<_Rig> create({bool auto = true, bool ready = true}) async {
    final rig = _Rig._(auto, ready);
    rig.auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
    await rig.auth.save('0102030405060708090a0b0c0d0e0f10');
    await rig.auth.saveMac('AA:BB:CC:DD:EE:FF');
    rig.session = BandSession(
      createLink: (_) {
        final link = _RigLink(rig);
        rig.links.add(link);
        return link;
      },
      delay: (_) => Future<void>.value(),
    );
    rig.service = BandSessionService(
      session: rig.session,
      auth: rig.auth,
      radio: rig.radio,
      scanner: rig.scanner,
    );
    return rig;
  }
}
