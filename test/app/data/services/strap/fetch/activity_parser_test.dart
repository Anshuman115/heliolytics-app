import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/activity_parser.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

List<int> _detail(DateTime at) {
  final millis = at.millisecondsSinceEpoch;
  return [
    0x01,
    0x0c,
    0x70,
    0x73,
    0x6d,
    0x68,
    for (var index = 0; index < 6; index++) (millis >> (8 * index)) & 0xff,
  ];
}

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

  test('detailTrackStarts reads one distinct u32 second per detail blob', () {
    final track = DateTime.utc(2026, 6, 22, 2, 20, 16);
    final later = DateTime.utc(2026, 6, 22, 5);
    expect(
      ActivityParser.detailTrackStarts(
        Uint8List.fromList([
          ..._detail(track.add(const Duration(milliseconds: 280))),
          ..._detail(track.add(const Duration(milliseconds: 900))),
        ]),
      ),
      {track.millisecondsSinceEpoch ~/ 1000},
      reason: 'two blobs of the same workout are one track start',
    );
    expect(
      ActivityParser.detailTrackStarts(
        Uint8List.fromList([..._detail(track), ..._detail(later)]),
      ),
      {
        track.millisecondsSinceEpoch ~/ 1000,
        later.millisecondsSinceEpoch ~/ 1000,
      },
    );
    expect(
      ActivityParser.detailTrackStarts(
        Uint8List.fromList([
          0x01, 0x0c, 0x70, 0x73, 0x6d, 0x68, //
          0, 0, 0, 0, 0, 0,
        ]),
      ),
      isEmpty,
      reason: 'an epoch-zero stamp is not a workout',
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
