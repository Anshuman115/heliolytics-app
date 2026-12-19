import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';

import '../../../../../support/fake_live_hr_strap.dart';

/// Throws while [armed], as an Obx does when a write lands mid-build.
StreamSubscription<T> _throwWhile<T>(
  Stream<T> stream,
  bool Function() armed,
  bool Function(T value) when,
) => stream.listen((value) {
  if (armed() && when(value)) throw StateError('marked dirty during build');
});

Future<void> _expectSyncCanStart(BandSessionService band) async {
  expect(band.snapshot.value.activeOp, BandSessionOp.none);
  final lease = await band.open(BandSessionOp.sync);
  expect(band.snapshot.value.activeOp, BandSessionOp.sync);
  lease.release();
  expect(band.snapshot.value.activeOp, BandSessionOp.none);
}

void main() {
  late FakeLiveHrSession session;
  late BandSessionService band;
  late LiveHrService live;

  setUp(() async {
    session = FakeLiveHrSession();
    (band, live) = await liveHrRig(session);
  });

  test('a lock observer that throws on take leaves no holder and the next '
      'start succeeds', () async {
    var armed = true;
    final sub = _throwWhile(
      band.snapshot.stream,
      () => armed,
      (snapshot) => snapshot.activeOp == BandSessionOp.liveHr,
    );

    await live.startMonitoring();

    expect(live.state.value.phase, LiveHrPhase.idle);
    expect(live.state.value.errorMessage, isNotNull);
    await _expectSyncCanStart(band);

    armed = false;
    await live.startMonitoring();
    expect(live.state.value.phase, LiveHrPhase.waiting);
    expect(band.snapshot.value.activeOp, BandSessionOp.liveHr);

    await live.stopMonitoring();
    await _expectSyncCanStart(band);
    await sub.cancel();
  });

  test('a state observer that throws on the first write leaves no lease or '
      'lock and a second start succeeds', () async {
    var armed = true;
    final sub = _throwWhile(
      live.state.stream,
      () => armed,
      (state) => state.phase == LiveHrPhase.starting,
    );

    await live.startMonitoring();
    armed = false;

    expect(live.state.value.phase, LiveHrPhase.waiting);
    expect(band.snapshot.value.activeOp, BandSessionOp.liveHr);
    await live.stopMonitoring();
    await _expectSyncCanStart(band);

    await live.startMonitoring();
    expect(live.state.value.isMonitoring, isTrue);
    await live.stopMonitoring();
    await sub.cancel();
  });

  test('every failing state write on a start leaves the lock free', () async {
    final sub = _throwWhile(
      live.state.stream,
      () => true,
      (state) => state.phase != LiveHrPhase.idle,
    );
    final lockSub = _throwWhile(
      band.snapshot.stream,
      () => true,
      (snapshot) => snapshot.activeOp == BandSessionOp.liveHr,
    );

    await live.startMonitoring();

    expect(live.state.value.isMonitoring, isFalse);
    await _expectSyncCanStart(band);
    await sub.cancel();
    await lockSub.cancel();
  });

  test(
    'a page that closes while the strap opens leaves the lock free',
    () async {
      session.gate = Completer<void>();

      final start = live.startMonitoring();
      expect(band.snapshot.value.activeOp, BandSessionOp.liveHr);
      await live.stopMonitoring();
      session.gate!.complete();
      await start;

      expect(live.state.value.phase, LiveHrPhase.idle);
      await _expectSyncCanStart(band);
    },
  );

  test('stop after a running start releases the lock', () async {
    await live.startMonitoring();
    expect(live.state.value.phase, LiveHrPhase.waiting);

    await live.stopMonitoring();

    expect(live.state.value.phase, LiveHrPhase.idle);
    await _expectSyncCanStart(band);
  });
}
