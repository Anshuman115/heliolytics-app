import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/activity_parser.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

void main() {
  test('lastSampleTime returns the last retained minute', () {
    final start = DateTime.utc(2026, 7, 26, 8);
    final type = strapRecordType(0x01)!;
    final page = Uint8List.fromList(List.filled(12, 1));

    expect(
      ActivityParser.lastSampleTime(
        type,
        page: page,
        stream: () => page,
        roundStart: start,
      ),
      start.add(const Duration(minutes: 2)),
    );
  });

  test('lastPaiRecordTime returns the latest PAI record time', () {
    final first = DateTime.utc(2026, 7, 26, 8);
    final latest = first.add(const Duration(minutes: 5));
    List<int> record(DateTime at) {
      final sec = at.millisecondsSinceEpoch ~/ 1000;
      return [
        1,
        sec & 0xff,
        (sec >> 8) & 0xff,
        (sec >> 16) & 0xff,
        (sec >> 24) & 0xff,
        ...List.filled(64, 0),
      ];
    }

    expect(
      ActivityParser.lastPaiRecordTime(
        Uint8List.fromList([...record(first), ...record(latest)]),
      ),
      latest,
    );
  });
}
