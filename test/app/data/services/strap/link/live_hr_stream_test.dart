import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/app/data/services/strap/link/live_hr_stream.dart';
import 'package:mocktail/mocktail.dart';

class _MockCharacteristic extends Mock implements BluetoothCharacteristic {}

void main() {
  late _MockCharacteristic characteristic;
  late StreamController<List<int>> notifications;
  late List<Uint8List> writes;
  late List<bool> notifyValues;
  late Future<void> Function(Uint8List) onWrite;

  setUp(() {
    characteristic = _MockCharacteristic();
    notifications = StreamController<List<int>>.broadcast();
    writes = [];
    notifyValues = [];
    onWrite = (chunk) async {
      writes.add(Uint8List.fromList(chunk));
    };
    when(() => characteristic.setNotifyValue(true)).thenAnswer((_) async {
      notifyValues.add(true);
      return true;
    });
    when(() => characteristic.setNotifyValue(false)).thenAnswer((_) async {
      notifyValues.add(false);
      return true;
    });
    when(
      () => characteristic.onValueReceived,
    ).thenAnswer((_) => notifications.stream);
  });

  tearDown(() async {
    await notifications.close();
  });

  EncryptedEndpoint endpoint() => EncryptedEndpoint(
    writeChunk: (chunk) => onWrite(chunk),
    writeAck: (_) async {},
    onPayload: (_, __) {},
  );

  LiveHrStream streamFor(EncryptedEndpoint endpoint, List<String> logs) =>
      LiveHrStream(comms: endpoint, hrChar: characteristic, log: logs.add);

  List<List<int>> commands() => [for (final chunk in writes) _payload(chunk)];

  test('stays silent until a valid sample arrives, then emits it', () {
    fakeAsync((async) {
      final stream = streamFor(endpoint(), []);
      final seen = <int>[];
      stream.bpmStream.listen(seen.add);
      unawaited(stream.start());
      async.flushMicrotasks();

      expect(stream.isRunning, isTrue);
      expect(commands(), [
        [0x04, 0x01],
      ]);
      async.elapse(const Duration(seconds: 9));
      expect(seen, isEmpty, reason: 'no sample has arrived yet');

      notifications.add([0x00, 72]);
      async.flushMicrotasks();
      expect(seen, [72]);

      notifications.add([0x00, 5]);
      notifications.add([0x01, 0x00]);
      notifications.add([0x01, 0x2c, 0x01]);
      async.flushMicrotasks();
      expect(seen, [72]);
    });
  });

  test('keepalive waits 10 s and never queues behind a stalled write', () {
    fakeAsync((async) {
      final stream = streamFor(endpoint(), []);
      unawaited(stream.start());
      async.flushMicrotasks();
      expect(commands(), [
        [0x04, 0x01],
      ]);

      async.elapse(const Duration(seconds: 9));
      expect(commands(), hasLength(1));
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(commands(), [
        [0x04, 0x01],
        [0x04, 0x02],
      ]);

      final gate = Completer<void>();
      onWrite = (chunk) {
        writes.add(Uint8List.fromList(chunk));
        return gate.future;
      };
      async.elapse(liveHrKeepaliveDelay);
      async.flushMicrotasks();
      expect(commands(), hasLength(3), reason: 'one keepalive is in flight');

      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();
      expect(
        commands(),
        hasLength(3),
        reason: 'a stalled send must not queue more keepalives',
      );

      gate.complete();
      async.flushMicrotasks();
      async.elapse(liveHrKeepaliveDelay);
      async.flushMicrotasks();
      expect(commands(), hasLength(4), reason: 'the next send waits for 10 s');

      unawaited(stream.stop());
      async.flushMicrotasks();
    });
  });

  test('a failed subscribe rolls the start back', () {
    fakeAsync((async) {
      when(() => characteristic.setNotifyValue(true)).thenAnswer((_) async {
        notifyValues.add(true);
        throw StateError('subscribe failed');
      });
      final stream = streamFor(endpoint(), []);
      final seen = <int>[];
      stream.bpmStream.listen(seen.add);

      Object? error;
      unawaited(
        stream.start().catchError((Object e) {
          error = e;
        }),
      );
      async.flushMicrotasks();

      expect(error, isA<StateError>());
      expect(stream.isRunning, isFalse);
      expect(commands(), [
        [0x04, 0x01],
        [0x04, 0x00],
      ]);
      expect(notifyValues, [true, false]);

      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(commands(), hasLength(2), reason: 'no keepalive after rollback');
      notifications.add([0x00, 70]);
      async.flushMicrotasks();
      expect(seen, isEmpty);
    });
  });

  test('stop cancels the keepalive and ignores a pending notification', () {
    fakeAsync((async) {
      final stream = streamFor(endpoint(), []);
      final seen = <int>[];
      stream.bpmStream.listen(seen.add);
      unawaited(stream.start());
      async.flushMicrotasks();
      notifications.add([0x00, 64]);
      async.flushMicrotasks();
      expect(seen, [64]);

      unawaited(stream.stop());
      async.flushMicrotasks();
      expect(stream.isRunning, isFalse);
      expect(commands(), [
        [0x04, 0x01],
        [0x04, 0x00],
      ]);
      expect(notifyValues, [true, false]);

      notifications.add([0x00, 99]);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(seen, [64]);
      expect(commands(), hasLength(2));
    });
  });

  test(
    'leaving mid-start leaves no subscription, keepalive or second stop',
    () {
      fakeAsync((async) {
        final gate = Completer<void>();
        onWrite = (chunk) {
          writes.add(Uint8List.fromList(chunk));
          if (_payload(chunk).first == 0x04 && _payload(chunk).last == 0x01) {
            return gate.future;
          }
          return Future<void>.value();
        };
        final stream = streamFor(endpoint(), []);
        final seen = <int>[];
        stream.bpmStream.listen(seen.add);
        unawaited(stream.start().catchError((Object _) {}));
        async.flushMicrotasks();
        expect(stream.isRunning, isTrue);
        expect(writes, hasLength(1));

        var stopped = false;
        unawaited(stream.stop().then((_) => stopped = true));
        async.flushMicrotasks();
        expect(
          stopped,
          isFalse,
          reason: 'the start command is still in flight',
        );

        gate.complete();
        async.flushMicrotasks();
        expect(stopped, isTrue);
        expect(stream.isRunning, isFalse);
        expect(commands(), [
          [0x04, 0x01],
          [0x04, 0x00],
        ]);
        expect(
          notifyValues,
          isEmpty,
          reason: 'never subscribed after the stop',
        );

        async.elapse(const Duration(seconds: 30));
        async.flushMicrotasks();
        expect(commands(), hasLength(2));
        notifications.add([0x00, 80]);
        async.flushMicrotasks();
        expect(seen, isEmpty);
      });
    },
  );

  test('leaving while the notify subscription opens turns it back off', () {
    fakeAsync((async) {
      final gate = Completer<void>();
      when(() => characteristic.setNotifyValue(true)).thenAnswer((_) async {
        notifyValues.add(true);
        await gate.future;
        return true;
      });
      final stream = streamFor(endpoint(), []);
      final seen = <int>[];
      stream.bpmStream.listen(seen.add);
      unawaited(stream.start().catchError((Object _) {}));
      async.flushMicrotasks();
      expect(notifyValues, [true]);

      unawaited(stream.stop());
      async.flushMicrotasks();
      gate.complete();
      async.flushMicrotasks();

      expect(stream.isRunning, isFalse);
      expect(commands(), [
        [0x04, 0x01],
        [0x04, 0x00],
      ]);
      expect(notifyValues, [true, false]);
      expect(notifications.hasListener, isFalse);

      notifications.add([0x00, 81]);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(seen, isEmpty);
      expect(commands(), hasLength(2));
    });
  });

  test('a closed link gets no stop command', () {
    fakeAsync((async) {
      final comms = endpoint();
      final stream = streamFor(comms, []);
      unawaited(stream.start());
      async.flushMicrotasks();

      comms.close();
      unawaited(stream.stop());
      async.flushMicrotasks();

      expect(commands(), [
        [0x04, 0x01],
      ]);
      expect(stream.isRunning, isFalse);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(commands(), hasLength(1));
    });
  });

  test('dispose stops the stream and its timers', () {
    fakeAsync((async) {
      final stream = streamFor(endpoint(), []);
      unawaited(stream.start());
      async.flushMicrotasks();

      stream.dispose();
      async.flushMicrotasks();

      expect(commands(), [
        [0x04, 0x01],
        [0x04, 0x00],
      ]);
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(commands(), hasLength(2));
    });
  });

  group('modern HR module (endpoint 0x0048 listed)', () {
    LiveHrStream modernStream(EncryptedEndpoint endpoint) => LiveHrStream(
      comms: endpoint,
      hrChar: null,
      log: (_) {},
      usesSampleEndpoint: () => true,
    );

    test('subscribes after the 05 00 open ack and emits 05 bpm samples', () {
      fakeAsync((async) {
        final stream = modernStream(endpoint());
        final seen = <int>[];
        stream.bpmStream.listen(seen.add);
        unawaited(stream.start());
        async.flushMicrotasks();
        expect(
          commands(),
          [
            [0x04, 0x01],
          ],
          reason: 'no subscribe before the strap acknowledges the open',
        );

        stream.onEndpointPayload(
          liveHrControlEndpoint,
          Uint8List.fromList([0x05, 0x00]),
        );
        async.flushMicrotasks();
        expect(commands(), [
          [0x04, 0x01],
          [0x03, 0x01],
        ]);

        stream.onEndpointPayload(
          liveHrSampleEndpoint,
          Uint8List.fromList([0x05, 0x48, 0x00]),
        );
        stream.onEndpointPayload(
          liveHrSampleEndpoint,
          Uint8List.fromList([0x05, 0x00, 0x00]),
        );
        async.flushMicrotasks();
        expect(seen, [72], reason: 'a zero frame is not a reading');
        expect(notifyValues, isEmpty, reason: 'the 2A37 path stays closed');

        unawaited(stream.stop());
        async.flushMicrotasks();
        expect(commands().skip(2), [
          [0x03, 0x00],
          [0x04, 0x00],
        ]);
      });
    });

    test('an open the strap never acknowledges fails and closes', () {
      fakeAsync((async) {
        final stream = modernStream(endpoint());
        Object? error;
        unawaited(stream.start().catchError((Object e) => error = e));
        async.elapse(liveHrOpenAckTimeout + const Duration(seconds: 1));
        async.flushMicrotasks();

        expect(error, isA<TimeoutException>());
        expect(stream.isRunning, isFalse);
        expect(commands(), [
          [0x04, 0x01],
          [0x04, 0x00],
        ]);
      });
    });
  });
}

List<int> _payload(Uint8List chunk) {
  final length = ByteData.sublistView(chunk).getUint32(5, Endian.little);
  return chunk.sublist(11, 11 + length);
}
