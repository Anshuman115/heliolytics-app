import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

class _Probe {
  int live = 0;
  int maxLive = 0;
}

class _Link extends BandLink {
  _Link(this.probe) : super((_) {});

  final _Probe probe;
  final result = Completer<BandFailure?>();
  Object? throwOnConnect;
  bool ready = true;
  @override
  bool strapAnswered = false;
  @override
  bool wentSilent = false;
  int disconnects = 0;
  bool _live = false;

  @override
  bool get isCommsReady => ready;

  @override
  Future<BandFailure?> connectAndAuth({
    required String mac,
    required Uint8List authKey,
  }) {
    _live = true;
    probe.live++;
    if (probe.live > probe.maxLive) probe.maxLive = probe.live;
    if (throwOnConnect != null) return Future.error(throwOnConnect!);
    return result.future;
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    if (_live) {
      _live = false;
      probe.live--;
    }
  }
}

class _Rig {
  final probe = _Probe();
  final links = <_Link>[];
  final delays = <Completer<void>>[];
  late final BandSession session = BandSession(
    createLink: (_) {
      final link = _Link(probe);
      links.add(link);
      return link;
    },
    delay: (_) {
      final c = Completer<void>();
      delays.add(c);
      return c.future;
    },
  );

  Future<BandConnectResult> connect() =>
      session.connect(mac: 'AA:BB:CC:DD:EE:FF', authKey: Uint8List(16));
}

Future<void> _pump() => Future<void>.delayed(Duration.zero);

BandFailure? _failure(BandConnectResult r) =>
    r is BandConnectFailed ? r.failure : null;

void main() {
  test(
    'disconnect during connect makes the late success interrupted',
    () async {
      final rig = _Rig();
      final result = rig.connect();
      await _pump();

      await rig.session.disconnect();
      rig.links.single.result.complete(null);

      expect(_failure(await result), BandFailure.interrupted);
      expect(rig.links.single.disconnects, greaterThan(0));
      expect(rig.probe.live, 0);
      expect(rig.session.link, isNull);
    },
  );

  test('an attempt reports connecting, authenticating and retrying', () async {
    final rig = _Rig();
    final phases = <BandConnectPhase>[];
    rig.session.onPhase = phases.add;

    final result = rig.connect();
    await _pump();
    expect(phases, [BandConnectPhase.connecting]);

    rig.links.single.phaseTap!(BandConnectPhase.authenticating);
    expect(phases, [
      BandConnectPhase.connecting,
      BandConnectPhase.authenticating,
    ]);

    rig.links.single.result.complete(BandFailure.unreachable);
    await _pump();
    expect(phases.last, BandConnectPhase.retrying);

    rig.delays.single.complete();
    await _pump();
    expect(rig.links, hasLength(2));
    expect(phases.last, BandConnectPhase.retrying);

    rig.links.last.result.complete(null);
    await result;
    expect(phases, [
      BandConnectPhase.connecting,
      BandConnectPhase.authenticating,
      BandConnectPhase.retrying,
      BandConnectPhase.retrying,
    ]);
  });

  test('disconnect during the retry delay creates no second link', () async {
    final rig = _Rig();
    final result = rig.connect();
    await _pump();
    rig.links.single.result.complete(BandFailure.unreachable);
    await _pump();
    expect(rig.delays, hasLength(1));

    await rig.session.disconnect();
    rig.delays.single.complete();

    expect(_failure(await result), BandFailure.interrupted);
    expect(rig.links, hasLength(1));
  });

  test(
    'a second connect creates its link only after the first settles',
    () async {
      final rig = _Rig();
      final first = rig.connect();
      await _pump();
      final second = rig.connect();
      await _pump();
      expect(rig.links[0].disconnects, greaterThan(0));
      expect(rig.probe.live, 0);
      expect(rig.links, hasLength(1));

      rig.links[0].result.complete(null);
      expect(_failure(await first), BandFailure.interrupted);
      await _pump();
      expect(rig.links, hasLength(2));

      rig.links[1].result.complete(null);
      expect(await second, isA<BandConnected>());
      expect(rig.probe.maxLive, 1);
      expect(rig.session.link, same(rig.links[1]));
    },
  );

  for (final failure in [
    BandFailure.keyRejected,
    BandFailure.workoutRunning,
  ]) {
    test('$failure is not retried', () async {
      final rig = _Rig();
      final result = rig.connect();
      await _pump();
      rig.links.single.result.complete(failure);

      expect(_failure(await result), failure);
      expect(rig.links, hasLength(1));
      expect(rig.delays, isEmpty);
      expect(rig.probe.live, 0);
    });
  }

  for (final failure in [BandFailure.unreachable, BandFailure.protocol]) {
    test('$failure is retried exactly once', () async {
      final rig = _Rig();
      final result = rig.connect();
      await _pump();
      rig.links[0].result.complete(failure);
      await _pump();
      rig.delays.single.complete();
      await _pump();
      rig.links[1].result.complete(failure);

      expect(_failure(await result), failure);
      expect(rig.links, hasLength(2));
      expect(rig.delays, hasLength(1));
      expect(rig.probe.live, 0);
    });
  }

  test('setup that returns without comms ready is unreachable', () async {
    final rig = _Rig();
    final result = rig.connect();
    await _pump();
    rig.links[0]
      ..ready = false
      ..result.complete(null);
    await _pump();
    rig.delays.single.complete();
    await _pump();
    rig.links[1]
      ..ready = false
      ..result.complete(null);

    expect(_failure(await result), BandFailure.unreachable);
    expect(rig.links.every((l) => l.disconnects > 0), isTrue);
    expect(rig.session.link, isNull);
  });

  group('connectWhenInRange', () {
    late _Rig rig;
    late List<BandConnectPhase> phases;
    late int returns;
    late List<BandConnectFailed> failedTries;

    Future<BandConnectResult> wait() => rig.session.connectWhenInRange(
      mac: 'AA:BB:CC:DD:EE:FF',
      authKey: Uint8List(16),
      onReturned: () => returns++,
      onTryFailed: failedTries.add,
    );

    /// The strap comes back for the newest link, then its setup fails.
    Future<void> failTry(BandFailure failure, {bool silent = false}) async {
      final link = rig.links.last
        ..strapAnswered = true
        ..wentSilent = silent;
      link.onInRange!();
      link.result.complete(failure);
      await _pump();
    }

    setUp(() {
      rig = _Rig();
      phases = [];
      returns = 0;
      failedTries = [];
      rig.session.onPhase = phases.add;
    });

    test('reports no phase before the strap is back', () async {
      final result = wait();
      await _pump();
      expect(phases, isEmpty);
      expect(returns, 0);

      rig.links.single.onInRange!();
      expect(returns, 1);
      expect(phases, [BandConnectPhase.connecting]);
      rig.links.single.result.complete(null);
      expect(await result, isA<BandConnected>());
      expect(rig.delays, isEmpty);
    });

    test('a strap in range that fails setup gets one retry', () async {
      final result = wait();
      await _pump();
      await failTry(BandFailure.protocol);
      rig.delays.single.complete();
      await _pump();
      await failTry(BandFailure.protocol);

      final failed = await result as BandConnectFailed;
      expect(failed.failure, BandFailure.protocol);
      expect(failed.strapInRange, isTrue);
      expect(failedTries, hasLength(1));
      expect(rig.links, hasLength(2));
      expect(rig.delays, hasLength(1));
      expect(rig.probe.live, 0);
    });

    test('a strap that goes out of range is waited for again', () async {
      final result = wait();
      await _pump();
      for (var i = 0; i < 3; i++) {
        await failTry(BandFailure.unreachable, silent: true);
        rig.delays.last.complete();
        await _pump();
        expect(rig.links, hasLength(i + 2));
      }

      rig.links.last.onInRange!();
      rig.links.last.result.complete(null);
      expect(await result, isA<BandConnected>());
      expect(rig.probe.maxLive, 1);
    });

    test('a connect takes over from the wait', () async {
      final waiting = wait();
      await _pump();
      final direct = rig.connect();
      rig.links.single.result.complete(BandFailure.interrupted);
      expect(_failure(await waiting), BandFailure.interrupted);
      await _pump();
      expect(rig.links, hasLength(2));
      expect(rig.links.last.onInRange, isNull);
      rig.links.last.result.complete(null);
      expect(await direct, isA<BandConnected>());
      expect(rig.probe.maxLive, 1);
    });
  });

  test('the GATT connect waits 30 s', () {
    expect(BandLink.gattConnectTimeout, const Duration(seconds: 30));
  });

  test('connectAndAuth throwing is unreachable and not retried', () async {
    final rig = _Rig();
    final link = rig;
    // The factory builds the link lazily; arm the throw through a probe link.
    final session = BandSession(
      createLink: (_) {
        final l = _Link(link.probe)..throwOnConnect = StateError('boom');
        link.links.add(l);
        return l;
      },
      delay: (_) {
        final c = Completer<void>();
        link.delays.add(c);
        return c.future;
      },
    );

    final result = await session.connect(
      mac: 'AA:BB:CC:DD:EE:FF',
      authKey: Uint8List(16),
    );

    expect(_failure(result), BandFailure.unreachable);
    expect(link.links, hasLength(1));
    expect(link.delays, isEmpty);
    expect(link.links.single.disconnects, greaterThan(0));
    expect(session.link, isNull);
  });
}
