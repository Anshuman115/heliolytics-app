import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/workout/strap_workout_protocol.dart';

import '../../../../support/scripted_strap.dart';

void main() {
  test('messages match the captured layout', () {
    expect(hex(strapWorkoutRequest(92)), '02 5c 00 00 01');
    expect(
      hex(strapWorkoutStarted(0x01020304)),
      '03 01 06 00 00 00 04 03 02 01 00 00 00 00',
    );
    expect(
      hex(strapWorkoutChange(StrapWorkoutAction.pause, 90)),
      '03 02 04 00 00 00 5a 00 00 00',
    );
    expect(
      hex(strapWorkoutChange(StrapWorkoutAction.end, 300)),
      '03 04 04 00 00 00 2c 01 00 00',
    );
  });

  test('the state reply decodes idle and running, and refuses the rest', () {
    StrapWorkoutState? parse(List<int> bytes) =>
        parseStrapWorkoutState(Uint8List.fromList(bytes));

    expect(parse([0x10, 0x06, 1, 0, 0])!.isActive, isFalse);
    final running = parse([0x10, 0x06, 1, 0, 1, 4, 3, 2, 1, 92])!;
    expect(running.paused, isFalse);
    expect(parse([0x10, 0x06, 1, 0, 3, 4, 3, 2, 1, 92])!.paused, isTrue);
    expect(running.startSec, 0x01020304);
    expect(running.sport, 92);
    expect(parse([0x10, 0x06, 1, 0, 1, 4, 3]), isNull);
    expect(parse([0x10, 0x06, 0, 0, 0]), isNull);
    expect(parse([0x14, 0, 0x24, 1, 0]), isNull);
  });
}
