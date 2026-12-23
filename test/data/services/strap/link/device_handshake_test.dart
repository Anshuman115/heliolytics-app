import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/data/services/strap/link/gatt_framing.dart';
import 'package:heliolytics/data/services/strap/link/pairing_curve_b163.dart';

const _pubKeyReply = 0x04;
const _sessionReply = 0x05;

void main() {
  late DeviceHandshake handshake;
  late List<String> failures;
  late int successes;
  late int writes;

  setUp(() {
    failures = [];
    successes = 0;
    writes = 0;
    handshake = DeviceHandshake(
      authKey: Uint8List(16),
      writeChunk: (_) async => writes++,
      onSuccess: () => successes++,
      onFailure: failures.add,
    );
  });

  void reply(int cmd, int status, [List<int> body = const []]) {
    final chunks = GattChunkEncoder().encode(
      DeviceHandshake.endpoint,
      Uint8List.fromList([0x10, cmd, status, ...body]),
    );
    for (final chunk in chunks) {
      handshake.onNotify(chunk);
    }
  }

  /// The strap's public key reply: 16 random bytes and a point on the curve.
  void replyPublicKey() => reply(_pubKeyReply, 0x01, [
    ...Uint8List(16),
    ...PairingCurveB163.generateKeypair().$2,
  ]);

  const expected = <int, BandFailure>{
    0x25: BandFailure.keyRejected,
    0x26: BandFailure.keyRejected,
    0x23: BandFailure.keyRejected,
    0x07: BandFailure.keyRejected,
    0x08: BandFailure.keyRejected,
    0x41: BandFailure.keyRejected,
    0x81: BandFailure.keyRejected,
    0x05: BandFailure.workoutRunning,
    0x02: BandFailure.protocol,
  };

  for (final cmd in [_pubKeyReply, _sessionReply]) {
    for (final entry in expected.entries) {
      test(
        'reply 0x${cmd.toRadixString(16)} status '
        '0x${entry.key.toRadixString(16)} is ${entry.value.name}',
        () async {
          await handshake.start();
          if (cmd == _sessionReply) replyPublicKey();
          reply(cmd, entry.key);

          expect(failures, hasLength(1));
          expect(handshake.failure, entry.value);
          expect(successes, 0);
        },
      );
    }
  }

  test('session reply 0x01 succeeds', () async {
    await handshake.start();
    replyPublicKey();
    reply(_sessionReply, 0x01);

    expect(successes, 1);
    expect(failures, isEmpty);
    expect(handshake.failure, isNull);
  });

  group('another app pairs with the strap at the same moment', () {
    test('its early replies are ignored and send no proof', () {
      replyPublicKey();
      reply(_sessionReply, 0x01);
      reply(_sessionReply, 0x25);

      expect(writes, 0);
      expect(handshake.sessionKey, isNull);
      expect(successes, 0);
      expect(failures, isEmpty);
    });

    test('a rejection after its early reply is not a wrong key', () async {
      replyPublicKey();
      await handshake.start();
      replyPublicKey();
      reply(_sessionReply, 0x25);

      expect(failures, hasLength(1));
      expect(handshake.failure, BandFailure.protocol);
    });

    test('a rejection after its late reply is not a wrong key', () async {
      await handshake.start();
      replyPublicKey();
      final session = handshake.sessionKey;
      final sent = writes;
      replyPublicKey();
      reply(_sessionReply, 0x25);

      expect(handshake.sessionKey, same(session));
      expect(writes, sent);
      expect(handshake.failure, BandFailure.protocol);
    });

    test('our own handshake still succeeds', () async {
      replyPublicKey();
      await handshake.start();
      replyPublicKey();
      reply(_sessionReply, 0x01);

      expect(successes, 1);
      expect(handshake.sessionKey, isNotNull);
      expect(failures, isEmpty);
    });
  });
}
