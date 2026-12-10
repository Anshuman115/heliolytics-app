import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/app/data/services/strap/link/gatt_framing.dart';

const _pubKeyReply = 0x04;
const _sessionReply = 0x05;

void main() {
  late DeviceHandshake handshake;
  late List<String> failures;
  late int successes;

  setUp(() {
    failures = [];
    successes = 0;
    handshake = DeviceHandshake(
      authKey: Uint8List(16),
      writeChunk: (_) async {},
      onSuccess: () => successes++,
      onFailure: failures.add,
    );
  });

  void reply(int cmd, int status) {
    final chunks = GattChunkEncoder().encode(
      DeviceHandshake.endpoint,
      Uint8List.fromList([0x10, cmd, status]),
    );
    for (final chunk in chunks) {
      handshake.onNotify(chunk);
    }
  }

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
        () {
          reply(cmd, entry.key);

          expect(failures, hasLength(1));
          expect(handshake.failure, entry.value);
          expect(successes, 0);
        },
      );
    }
  }

  test('session reply 0x01 succeeds', () {
    reply(_sessionReply, 0x01);

    expect(successes, 1);
    expect(failures, isEmpty);
    expect(handshake.failure, isNull);
  });
}
