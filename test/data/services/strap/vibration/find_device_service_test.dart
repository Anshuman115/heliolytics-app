import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class _MockLink extends Mock implements BandLink {}

const _connected = BandSessionSnapshot(linkState: BandLinkState.connected);
final _ack = Uint8List.fromList([0x04, 0x01]);

class _Fixture {
  _Fixture() {
    when(() => band.snapshot).thenReturn(snapshot);
    when(() => band.withLink<void>(any(), any())).thenAnswer((call) async {
      final body =
          call.positionalArguments[1] as Future<void> Function(BandLink);
      await body(link);
    });
    when(() => link.endpointList).thenReturn(null);
    when(
      () => link.awaitEndpointPayload(any(), timeout: any(named: 'timeout')),
    ).thenAnswer((_) async => _ack);
    when(
      () => link.sendEndpointPayload(
        any(),
        any(),
        encrypt: any(named: 'encrypt'),
      ),
    ).thenAnswer((call) async {
      final payload = call.positionalArguments[1] as List<int>;
      sent.add(payload.first);
      if (failSend != null && payload.first == failSend) {
        throw StateError('send');
      }
    });
    service = FindDeviceService(
      log: logs.add,
      band: band,
      maxRun: const Duration(seconds: 60),
    );
  }

  final _MockBand band = _MockBand();
  final _MockLink link = _MockLink();
  final Rx<BandSessionSnapshot> snapshot = Rx(_connected);
  final List<int> sent = [];
  final List<String> logs = [];
  int? failSend;
  late final FindDeviceService service;
}

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(<int>[]);
    registerFallbackValue(Duration.zero);
  });

  test('start sends 03 on 0x001a, takes the ack and shows finding', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      async.flushMicrotasks();

      expect(f.sent, [0x03]);
      verify(() => f.band.endOwnerHold()).called(1);
      expect(f.service.finding.value, isTrue);
      expect(f.service.failure.value, isNull);
      verify(
        () => f.link.sendEndpointPayload(
          findDeviceEndpoint,
          [0x03],
          encrypt: true,
        ),
      ).called(1);
      expect(f.logs, contains('→ find device start 03'));
      expect(f.logs, contains('← find device start reply 04 01'));
    });
  });

  test('a send failure after start still sends stop', () {
    fakeAsync((async) {
      final f = _Fixture()..failSend = 0x03;
      f.service.start();
      async.flushMicrotasks();

      expect(f.sent, [0x03, 0x06]);
      expect(f.service.finding.value, isFalse);
      expect(f.service.failure.value, FindDeviceFailure.startFailed);
    });
  });

  test('a start with no ack rolls back and stops', () {
    fakeAsync((async) {
      final f = _Fixture();
      when(
        () => f.link.awaitEndpointPayload(
          any(),
          timeout: any(named: 'timeout'),
        ),
      ).thenAnswer((_) async => null);
      f.service.start();
      async.flushMicrotasks();

      expect(f.sent, [0x03, 0x06]);
      expect(f.service.finding.value, isFalse);
      expect(f.service.failure.value, FindDeviceFailure.startFailed);
    });
  });

  test('Stop racing Start ends stopped, with stop as the last command', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      f.service.stop();
      async.flushMicrotasks();

      expect(f.sent.last, 0x06);
      expect(f.service.finding.value, isFalse);
      expect(f.service.failure.value, isNull);
    });
  });

  test('stop sends 06 and clears the indicator', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      async.flushMicrotasks();
      f.service.stop();
      async.flushMicrotasks();

      expect(f.sent, [0x03, 0x06]);
      expect(f.service.finding.value, isFalse);
    });
  });

  test('a failed stop is a visible failure and not a stuck indicator', () {
    fakeAsync((async) {
      final f = _Fixture()..failSend = 0x06;
      f.service.start();
      async.flushMicrotasks();
      f.service.stop();
      async.flushMicrotasks();

      expect(f.service.finding.value, isFalse);
      expect(f.service.failure.value, FindDeviceFailure.stopFailed);
    });
  });

  test('the 60 s limit stops the buzz, not before', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 59));
      expect(f.service.finding.value, isTrue);
      expect(f.sent, [0x03]);

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(f.service.finding.value, isFalse);
      expect(f.sent, [0x03, 0x06]);
    });
  });

  test('the strap found event 07 stops the indicator without a send', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      async.flushMicrotasks();

      f.service.handleEvent(Uint8List.fromList([0x07]));
      async.flushMicrotasks();

      expect(f.service.finding.value, isFalse);
      expect(f.sent, [0x03]);
      // The 60 s timer is gone too.
      async.elapse(const Duration(seconds: 61));
      async.flushMicrotasks();
      expect(f.sent, [0x03]);
    });
  });

  test('a disconnect clears the timer and the indicator without a send', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      async.flushMicrotasks();

      f.snapshot.value = const BandSessionSnapshot();
      async.flushMicrotasks();

      expect(f.service.finding.value, isFalse);
      async.elapse(const Duration(seconds: 61));
      async.flushMicrotasks();
      expect(f.sent, [0x03]);
    });
  });

  test('a new link clears the failure of an earlier find', () {
    fakeAsync((async) {
      final f = _Fixture()..failSend = 0x03;
      f.service.start();
      async.flushMicrotasks();
      f.snapshot.value = const BandSessionSnapshot();
      async.flushMicrotasks();
      expect(f.service.failure.value, FindDeviceFailure.startFailed);

      f.snapshot.value = _connected;
      async.flushMicrotasks();
      expect(f.service.failure.value, isNull);
    });
  });

  test('a second start while finding sends nothing more', () {
    fakeAsync((async) {
      final f = _Fixture();
      f.service.start();
      f.service.start();
      async.flushMicrotasks();

      expect(f.sent, [0x03]);
    });
  });

  test('a start that has to connect first keeps showing finding', () {
    fakeAsync((async) {
      final f = _Fixture()..snapshot.value = const BandSessionSnapshot();
      when(() => f.band.withLink<void>(any(), any())).thenAnswer((call) async {
        f.snapshot.value = const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        );
        f.snapshot.value = _connected;
        final body =
            call.positionalArguments[1] as Future<void> Function(BandLink);
        await body(f.link);
      });
      async.flushMicrotasks();

      f.service.start();
      async.flushMicrotasks();

      expect(f.service.finding.value, isTrue);
      f.service.stop();
      async.flushMicrotasks();
    });
  });
}
