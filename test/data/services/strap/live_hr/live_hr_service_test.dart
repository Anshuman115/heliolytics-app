import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockBandSessionService extends Mock implements BandSessionService {}

class _MockBandLease extends Mock implements BandLease {}

class _MockBandLink extends Mock implements BandLink {}

void main() {
  setUpAll(() {
    registerFallbackValue(() {});
    registerFallbackValue(() async => const Stream<int>.empty());
    registerFallbackValue(() async {});
  });

  late _MockBandSessionService band;
  late _MockBandLease lease;
  late _MockBandLink link;
  late StreamController<int> bpm;
  late void Function()? lost;

  setUp(() {
    band = _MockBandSessionService();
    lease = _MockBandLease();
    link = _MockBandLink();
    bpm = StreamController<int>.broadcast();
    lost = null;
    _stubLease(lease, link, bpm);
    when(() => band.inTurn<Stream<int>>(any())).thenAnswer(
      (call) =>
          (call.positionalArguments.first as Future<Stream<int>> Function())(),
    );
    when(() => band.inTurn<void>(any())).thenAnswer(
      (call) => (call.positionalArguments.first as Future<void> Function())(),
    );
    when(() => band.open(BandSessionOp.liveHr)).thenAnswer((_) async => lease);
    when(() => lease.onLost(any())).thenAnswer((invocation) {
      lost = invocation.positionalArguments.first as void Function();
    });
  });

  tearDown(() async {
    await bpm.close();
  });

  test('stays waiting in silence and never expires before a sample', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);

      expect(service.state.value.phase, LiveHrPhase.waiting);
      expect(service.state.value.isWaiting, isTrue);
      expect(service.state.value.isLive, isFalse);
      expect(service.state.value.bpm, isNull);
      expect(service.state.value.sampledAt, isNull);
      expect(service.hasFreshnessTimer, isTrue);

      async.elapse(const Duration(seconds: 30));
      expect(service.state.value.phase, LiveHrPhase.waiting);
      expect(service.state.value.bpm, isNull);
    });
  });

  test('a valid sample is fresh and expires at 10 s of age', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      final firstAt = _clockNow(async);
      bpm.add(72);
      async.flushMicrotasks();

      expect(service.state.value.phase, LiveHrPhase.fresh);
      expect(service.state.value.isLive, isTrue);
      expect(service.state.value.bpm, 72);
      expect(service.state.value.sampledAt, firstAt);
      expect(service.state.value.recentSamples, hasLength(1));

      async.elapse(const Duration(seconds: 9));
      expect(service.state.value.isLive, isTrue);

      async.elapse(const Duration(seconds: 1));
      expect(service.state.value.phase, LiveHrPhase.stale);
      expect(service.state.value.isLive, isFalse);
      expect(service.state.value.isStale, isTrue);
      expect(service.state.value.bpm, 72);
      expect(service.state.value.sampledAt, firstAt);
      expect(service.state.value.isMonitoring, isTrue);
      verifyNever(() => lease.release());
    });
  });

  test('expiry is checked every 2 s, not at the sample instant', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      async.elapse(const Duration(seconds: 1));
      final sampledAt = _clockNow(async);
      bpm.add(70);
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 9));
      expect(
        service.state.value.isLive,
        isTrue,
        reason: 'age is 9 s at the tenth second',
      );
      async.elapse(const Duration(seconds: 2));
      expect(service.state.value.isStale, isTrue);
      expect(service.state.value.bpm, 70);
      expect(service.state.value.sampledAt, sampledAt);
    });
  });

  test('a new sample in the same run restores fresh', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      bpm.add(72);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));
      expect(service.state.value.isStale, isTrue);

      async.elapse(const Duration(seconds: 2));
      final recoveredAt = _clockNow(async);
      bpm.add(88);
      async.flushMicrotasks();

      expect(service.state.value.phase, LiveHrPhase.fresh);
      expect(service.state.value.bpm, 88);
      expect(service.state.value.sampledAt, recoveredAt);
      expect(service.state.value.recentSamples, hasLength(2));

      async.elapse(const Duration(seconds: 10));
      expect(service.state.value.isStale, isTrue);
      expect(service.state.value.sampledAt, recoveredAt);
    });
  });

  test('stop clears the run, cancels freshness and ignores a pending sample', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      bpm.add(64);
      async.flushMicrotasks();

      _stop(service, async);

      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.state.value.bpm, isNull);
      expect(service.state.value.recentSamples, isEmpty);
      expect(service.hasFreshnessTimer, isFalse);
      verify(() => link.stopLiveHeartRate()).called(1);
      verify(() => lease.release()).called(1);

      bpm.add(99);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.state.value.bpm, isNull);
    });
  });

  test('a sample from an older run cannot make the new run fresh', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      final firstRun = bpm;
      firstRun.add(70);
      async.flushMicrotasks();
      expect(service.state.value.isLive, isTrue);

      _stop(service, async);
      final secondRun = StreamController<int>.broadcast();
      addTearDown(secondRun.close);
      when(() => link.startLiveHeartRate()).thenAnswer(
        (_) async => secondRun.stream,
      );
      _start(service, async);
      expect(service.state.value.phase, LiveHrPhase.waiting);

      firstRun.add(90);
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.waiting);
      expect(service.state.value.bpm, isNull);
      expect(service.state.value.recentSamples, isEmpty);

      secondRun.add(86);
      async.flushMicrotasks();
      expect(service.state.value.isLive, isTrue);
      expect(service.state.value.bpm, 86);
    });
  });

  test('link loss clears the value immediately and stops without a restart', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      bpm.add(75);
      async.flushMicrotasks();
      expect(service.state.value.isLive, isTrue);

      lost!();
      async.flushMicrotasks();

      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.state.value.bpm, isNull);
      expect(
        service.state.value.errorMessage,
        'Strap disconnected. Live heart rate stopped.',
      );
      expect(service.hasFreshnessTimer, isFalse);
      verify(() => link.stopLiveHeartRate()).called(1);
      verify(() => lease.release()).called(1);

      bpm.add(80);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.idle);
      verify(() => band.open(BandSessionOp.liveHr)).called(1);
    });
  });

  test('a failed subscribe leaves no lease, timer or stale update', () {
    fakeAsync((async) {
      when(() => link.startLiveHeartRate()).thenThrow(
        StateError('Strap has no heart-rate characteristic'),
      );
      final service = _newService(band, async);
      _start(service, async);

      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(
        service.state.value.errorMessage,
        'Live heart rate could not start.',
      );
      expect(service.hasFreshnessTimer, isFalse);
      verify(() => lease.release()).called(1);
      verifyNever(() => lease.onLost(any()));

      async.elapse(const Duration(seconds: 30));
      expect(service.state.value.phase, LiveHrPhase.idle);
    });
  });

  test('a busy strap reports its own message and holds nothing', () {
    fakeAsync((async) {
      when(() => band.open(BandSessionOp.liveHr)).thenThrow(
        const BandUnavailable('Another strap operation is running.'),
      );
      final service = _newService(band, async);
      _start(service, async);

      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(
        service.state.value.errorMessage,
        'Another strap operation is running.',
      );
      expect(service.hasFreshnessTimer, isFalse);
      verifyNever(() => link.startLiveHeartRate());
    });
  });

  test('leaving while the lease opens releases it and starts nothing', () {
    fakeAsync((async) {
      final pending = Completer<BandLease>();
      when(() => band.open(BandSessionOp.liveHr)).thenAnswer(
        (_) => pending.future,
      );
      final service = _newService(band, async);
      _start(service, async);
      expect(service.state.value.phase, LiveHrPhase.starting);
      expect(service.state.value.isConnecting, isTrue);

      _stop(service, async);
      expect(service.state.value.phase, LiveHrPhase.idle);

      pending.complete(lease);
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.hasFreshnessTimer, isFalse);
      verify(() => lease.release()).called(1);
      verifyNever(() => link.startLiveHeartRate());
      verifyNever(() => lease.onLost(any()));

      async.elapse(const Duration(seconds: 30));
      expect(service.state.value.phase, LiveHrPhase.idle);
    });
  });

  test('leaving while the stream opens stops it and releases the lease', () {
    fakeAsync((async) {
      final pending = Completer<Stream<int>>();
      when(() => link.startLiveHeartRate()).thenAnswer((_) => pending.future);
      final service = _newService(band, async);
      _start(service, async);
      expect(service.state.value.phase, LiveHrPhase.starting);

      _stop(service, async);
      expect(service.state.value.phase, LiveHrPhase.idle);

      pending.complete(bpm.stream);
      async.flushMicrotasks();

      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.hasFreshnessTimer, isFalse);
      verify(() => link.stopLiveHeartRate()).called(1);
      verify(() => lease.release()).called(1);
      verifyNever(() => lease.onLost(any()));

      bpm.add(77);
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.idle);
      expect(service.state.value.bpm, isNull);
    });
  });

  test('a superseded start releases its lease and never updates the new run', () {
    fakeAsync((async) {
      final firstLease = _MockBandLease();
      final firstLink = _MockBandLink();
      final firstRun = StreamController<int>.broadcast();
      addTearDown(firstRun.close);
      _stubLease(firstLease, firstLink, firstRun);
      final pending = Completer<Stream<int>>();
      when(() => firstLink.startLiveHeartRate()).thenAnswer(
        (_) => pending.future,
      );
      when(() => band.open(BandSessionOp.liveHr)).thenAnswer(
        (_) async => firstLease,
      );

      final service = _newService(band, async);
      _start(service, async);
      expect(service.state.value.phase, LiveHrPhase.starting);

      _stop(service, async);
      async.flushMicrotasks();

      final secondLease = _MockBandLease();
      final secondLink = _MockBandLink();
      final secondRun = StreamController<int>.broadcast();
      addTearDown(secondRun.close);
      _stubLease(secondLease, secondLink, secondRun);
      when(() => band.open(BandSessionOp.liveHr)).thenAnswer(
        (_) async => secondLease,
      );
      _start(service, async);
      expect(service.state.value.phase, LiveHrPhase.waiting);

      pending.complete(firstRun.stream);
      async.flushMicrotasks();

      expect(service.state.value.phase, LiveHrPhase.waiting);
      verify(() => firstLease.release()).called(1);
      verify(() => firstLink.stopLiveHeartRate()).called(1);
      verifyNever(() => firstLease.onLost(any()));

      firstRun.add(120);
      async.flushMicrotasks();
      expect(service.state.value.phase, LiveHrPhase.waiting);
      expect(service.state.value.bpm, isNull);

      secondRun.add(85);
      async.flushMicrotasks();
      expect(service.state.value.isLive, isTrue);
      expect(service.state.value.bpm, 85);
    });
  });

  test('dispose cancels freshness and releases the lease', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      bpm.add(70);
      async.flushMicrotasks();

      service.onClose();
      async.flushMicrotasks();

      expect(service.hasFreshnessTimer, isFalse);
      verify(() => lease.release()).called(1);
      verify(() => link.stopLiveHeartRate()).called(1);

      async.elapse(const Duration(seconds: 30));
      verifyNever(() => link.stopLiveHeartRate());
    });
  });

  test('Start live restarts a run that went stale', () {
    fakeAsync((async) {
      final service = _newService(band, async);
      _start(service, async);
      bpm.add(72);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));
      expect(service.state.value.isStale, isTrue);

      _start(service, async);

      expect(service.state.value.phase, LiveHrPhase.waiting);
      verify(() => lease.release()).called(1);
      verify(() => band.open(BandSessionOp.liveHr)).called(2);
    });
  });
}

void _stubLease(
  _MockBandLease lease,
  _MockBandLink link,
  StreamController<int> bpm,
) {
  when(() => lease.link).thenReturn(link);
  when(() => lease.release()).thenAnswer((_) {});
  when(() => lease.onLost(any())).thenAnswer((invocation) {});
  when(() => link.startLiveHeartRate()).thenAnswer((_) async => bpm.stream);
  when(() => link.stopLiveHeartRate()).thenAnswer((_) async {});
}

void _start(LiveHrService service, FakeAsync async) {
  unawaited(service.startMonitoring());
  async.flushMicrotasks();
}

void _stop(LiveHrService service, FakeAsync async) {
  unawaited(service.stopMonitoring());
  async.flushMicrotasks();
}

LiveHrService _newService(_MockBandSessionService band, FakeAsync async) {
  final clock = async.getClock(DateTime.utc(2026, 12, 10, 9));
  return LiveHrService(band: band, now: () => clock.now());
}

/// The same instant [LiveHrService] sees inside this fake-async zone.
DateTime _clockNow(FakeAsync async) =>
    async.getClock(DateTime.utc(2026, 12, 10, 9)).now();
