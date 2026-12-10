import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/clock/strap_clock_write.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

/// Replies to [awaitEndpointPayload] from [replies] in order, then null.
class _ScriptedClockLink extends BandLink {
  _ScriptedClockLink({void Function(String)? log}) : super(log ?? (_) {});

  final replies = <Uint8List>[];
  final requests = <({int endpoint, List<int> payload, bool encrypt})>[];
  int waits = 0;
  int disconnects = 0;

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    waits++;
    expect(endpoint, strapClockEndpoint);
    return replies.isEmpty ? null : replies.removeAt(0);
  }

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    requests.add((endpoint: endpoint, payload: payload, encrypt: encrypt));
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    await super.disconnect();
  }
}

void main() {
  group('BandLink.writeClock', () {
    test('sends 05 unencrypted on 0x0047 and accepts 06 01', () async {
      final link = _ScriptedClockLink()..replies.add(_hex('06 01'));

      expect(await link.writeClock(), isTrue);

      expect(link.requests, hasLength(1));
      expect(link.requests.single.endpoint, strapClockEndpoint);
      expect(link.requests.single.payload.first, 0x05);
      expect(link.requests.single.payload, hasLength(12));
      expect(link.requests.single.encrypt, isFalse);
      expect(link.waits, 1);
    });

    test('waits once more when the strap sends 02 02 first', () async {
      final link = _ScriptedClockLink()
        ..replies.addAll([_hex('02 02'), _hex('06 01')]);

      expect(await link.writeClock(), isTrue);

      expect(link.waits, 2);
      expect(link.requests, hasLength(1));
    });

    test('no reply returns false and keeps the link up', () async {
      final link = _ScriptedClockLink();

      expect(await link.writeClock(), isFalse);

      expect(link.disconnects, 0);
    });

    test('a 02 02 reply with no 06 01 returns false', () async {
      final link = _ScriptedClockLink()..replies.add(_hex('02 02'));

      expect(await link.writeClock(), isFalse);

      expect(link.disconnects, 0);
    });
  });
}
