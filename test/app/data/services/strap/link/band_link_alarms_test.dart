import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

void main() {
  test(
    'a 0F push on the alarm endpoint tells the owner and answers no waiter',
    () async {
      final logs = <String>[];
      final link = BandLink(logs.add);
      var pushes = 0;
      link.onAlarmsChanged = () => pushes++;
      final waiting = link.awaitEndpointPayload(
        0x000F,
        timeout: const Duration(milliseconds: 50),
      );

      link.handleEndpointPayload(0x000F, Uint8List.fromList([0x0F]));
      final reply = await waiting;

      expect(pushes, 1);
      expect(reply, isNull, reason: 'the push is not the answer to a command');
      expect(
        logs.any(
          (line) => line.contains('0x000f') && line.contains('alarms changed'),
        ),
        isTrue,
      );
    },
  );

  test('another alarm payload still answers the waiting command', () async {
    final link = BandLink((_) {});
    var pushes = 0;
    link.onAlarmsChanged = () => pushes++;
    final waiting = link.awaitEndpointPayload(0x000F);

    link.handleEndpointPayload(0x000F, Uint8List.fromList([0x0A, 0x00]));

    expect(await waiting, [0x0A, 0x00]);
    expect(pushes, 0);
  });
}
