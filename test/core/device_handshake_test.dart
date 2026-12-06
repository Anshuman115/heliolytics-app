import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/strap/link/device_handshake.dart';
import 'package:heliolytics/strap/link/gatt_framing.dart';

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

  void sessionReply(int status) {
    final chunks = GattChunkEncoder().encode(
      DeviceHandshake.endpoint,
      Uint8List.fromList([0x10, 0x05, status]),
    );
    for (final chunk in chunks) {
      handshake.onNotify(chunk);
    }
  }

  test('session reply 0x25 fails once and marks the key as rejected', () {
    sessionReply(0x25);

    expect(failures, hasLength(1));
    expect(handshake.keyRejected, isTrue);
    expect(successes, 0);
  });

  test('another session reply status fails without a key rejection', () {
    sessionReply(0x02);

    expect(failures, hasLength(1));
    expect(handshake.keyRejected, isFalse);
    expect(successes, 0);
  });

  test('session reply 0x01 succeeds', () {
    sessionReply(0x01);

    expect(successes, 1);
    expect(failures, isEmpty);
    expect(handshake.keyRejected, isFalse);
  });
}
