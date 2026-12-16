import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/workout_parser.dart';

void main() {
  test('parseStream skips a truncated trailing blob without throwing', () {
    final start = DateTime.utc(2026, 6, 22, 2, 20, 16);
    final summary = [
      0x0a,
      0x03,
      0x32,
      0x2e,
      0x31,
      ..._message(start, sportType: 92, durationSec: 5400),
    ];
    final truncated = [
      0x0a,
      0x03,
      0x32,
      0x2e,
      0x31,
      0x12,
      0x08,
      0x08,
    ];

    final parsed = WorkoutParser.parseStream(
      Uint8List.fromList([...summary, 0x00, 0x00, ...truncated]),
    );

    expect(parsed, hasLength(1));
    expect(parsed.single.start, start);
    expect(parsed.single.sportType, 92);
    expect(parsed.single.durationSec, 5400);
  });
}

List<int> _message(
  DateTime start, {
  required int sportType,
  required int durationSec,
}) {
  final sec = start.millisecondsSinceEpoch ~/ 1000;
  final meta = [0x08, ..._varint(sec), 0x18, ..._varint(sportType)];
  final duration = [0x08, ..._varint(durationSec)];
  return [
    0x12,
    meta.length,
    ...meta,
    0x3a,
    duration.length,
    ...duration,
  ];
}

List<int> _varint(int value) {
  final out = <int>[];
  var rest = value;
  while (rest > 0x7f) {
    out.add((rest & 0x7f) | 0x80);
    rest >>= 7;
  }
  out.add(rest);
  return out;
}
