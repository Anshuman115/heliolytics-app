import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/workout_parser.dart';

/// Paging anchor extraction for Huami activity-fetch streams.
class ActivityParser {
  static const _detailHeader = [0x01, 0x0c, 0x70, 0x73, 0x6d, 0x68];
  static const _detailTimestampBytes = 6;
  static const _minEpochMillis = 946684800000;
  static const _maxEpochMillis = 4102444800000;

  /// Time of the last record received, or null when none can be read. Reads
  /// the latest [page], except for layouts whose records can straddle a page
  /// boundary, which read the [stream] of every page so far.
  static DateTime? lastSampleTime(
    StrapRecordType? type, {
    required Uint8List page,
    required Uint8List Function() stream,
    required DateTime roundStart,
  }) {
    if (type == null || page.isEmpty) return null;
    return switch (type.layout) {
      RecordLayout.workoutSummary => _lastWorkoutTime(stream()),
      RecordLayout.workoutDetail => _lastWorkoutDetailTime(page),
      RecordLayout.roundRelative => _lastRoundRelative(type, page, roundStart),
      RecordLayout.epochStamped => _lastEpochStride(
        page,
        type.stride,
        header: type.header,
        headerOptional: type.headerOptional,
      ),
      RecordLayout.perSecondBlocks => _lastBlockSample(page),
      RecordLayout.opaque => null,
    };
  }

  static DateTime? _lastRoundRelative(
    StrapRecordType type,
    Uint8List raw,
    DateTime roundStart,
  ) {
    final count = raw.length ~/ type.strideFor(raw.length);
    if (count == 0) return null;
    return roundStart.add(Duration(minutes: count - 1));
  }

  static DateTime? _lastEpochStride(
    Uint8List raw,
    int stride, {
    int? header,
    bool headerOptional = false,
  }) {
    var start = 0;
    if (headerOptional) {
      start = raw.length % stride == 1 ? 1 : 0;
    } else if (header != null) {
      if (raw.isEmpty || raw[0] != header) return null;
      start = 1;
    }
    DateTime? last;
    for (var i = start; i + stride <= raw.length; i += stride) {
      final sec = ByteData.sublistView(
        raw,
        i,
        i + 4,
      ).getUint32(0, Endian.little);
      if (sec >= 1577836800) {
        last = DateTime.fromMillisecondsSinceEpoch(sec * 1000, isUtc: true);
      }
    }
    return last;
  }

  /// Time of the last real sample of a 0x57 page: the latest block second
  /// whose bpm byte is not 0xFF padding. A block cut short ends the scan.
  static DateTime? _lastBlockSample(Uint8List raw) {
    const header = 6;
    var best = 0;
    var offset = 0;
    while (offset + header <= raw.length) {
      final data = ByteData.sublistView(raw, offset, offset + header);
      final sec = data.getUint32(0, Endian.little);
      final count = data.getUint16(4, Endian.little);
      final end = offset + header + count;
      if (end > raw.length) break;
      if (sec >= 1577836800) {
        for (var i = count - 1; i >= 0; i--) {
          if (raw[offset + header + i] == 0xFF) continue;
          if (sec + i > best) best = sec + i;
          break;
        }
      }
      offset = end;
    }
    if (best == 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(best * 1000, isUtc: true);
  }

  static DateTime? _lastWorkoutTime(Uint8List raw) {
    final wk = WorkoutParser.parseStream(raw);
    if (wk.isEmpty) return null;
    var last = wk.first.start;
    for (final w in wk) {
      if (w.start.isAfter(last)) last = w.start;
    }
    return last;
  }

  static DateTime? _lastWorkoutDetailTime(Uint8List raw) {
    DateTime? last;
    for (
      var offset = 0;
      offset + _detailHeader.length + _detailTimestampBytes <= raw.length;
      offset++
    ) {
      if (!_matches(raw, offset, _detailHeader)) continue;
      var millis = 0;
      final timestampOffset = offset + _detailHeader.length;
      for (var index = 0; index < _detailTimestampBytes; index++) {
        millis |= raw[timestampOffset + index] << (8 * index);
      }
      if (millis < _minEpochMillis || millis > _maxEpochMillis) continue;
      final timestamp = DateTime.fromMillisecondsSinceEpoch(
        millis,
        isUtc: true,
      );
      if (last == null || timestamp.isAfter(last)) last = timestamp;
    }
    return last;
  }

  static bool _matches(Uint8List raw, int offset, List<int> marker) {
    for (var index = 0; index < marker.length; index++) {
      if (raw[offset + index] != marker[index]) return false;
    }
    return true;
  }
}
