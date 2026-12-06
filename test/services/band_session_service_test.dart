import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/services/band_session_service.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/link/band_session.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

import '../core/strap_health_config_provider_test.dart' show MemoryStore;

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
    return BandConnected(current = _FakeLink());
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
}) async {
  final auth = AuthKeyStorage(store: MemoryStore());
  if (paired) {
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac(mac);
  }
  final session = _FakeSession(failure: failure);
  return (BandSessionService(session: session, auth: auth), session);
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
    BandFailure.bindingRequired:
        'The strap needs to be bound in the Zepp app again.',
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
}
