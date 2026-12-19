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
      RecordLayout.workoutEffect => _effectTime(page, roundStart),
      RecordLayout.versionedEpoch => _lastVersionedTime(page),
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

  /// Time of the last whole PAI record in [records] (0x0D layout), or null.
  static DateTime? lastPaiRecordTime(Uint8List records) =>
      _lastVersionedTime(records);

  static const Map<int, int> _paiRecordSize = {
    1: 69,
    2: 97,
    3: 97,
    4: 99,
    5: 102,
  };

  /// Time of the last whole record of a 0x0D page. Each record's size comes
  /// from its own version byte, so a mixed-version page reads through. An
  /// unknown version or a cut-short record ends the scan.
  static DateTime? _lastVersionedTime(Uint8List raw) {
    var offset = 0;
    DateTime? last;
    while (offset + 5 <= raw.length) {
      final size = _paiRecordSize[raw[offset]];
      if (size == null || offset + size > raw.length) break;
      final sec = ByteData.sublistView(
        raw,
        offset + 1,
        offset + 5,
      ).getUint32(0, Endian.little);
      if (sec >= 1577836800) {
        last = DateTime.fromMillisecondsSinceEpoch(sec * 1000, isUtc: true);
      }
      offset += size;
    }
    return last;
  }

  /// Later of the START header time and the workout end (field 26 when
  /// positive, else the header time). Only top-level field 26 is read.
  static DateTime _effectTime(Uint8List raw, DateTime header) {
    final end = _topLevelVarint(raw, 26);
    if (end == null || end <= 0) return header;
    final time = DateTime.fromMillisecondsSinceEpoch(end * 1000, isUtc: true);
    return time.isAfter(header) ? time : header;
  }

  static int? _topLevelVarint(Uint8List d, int field) {
    (int, int)? varint(int at) {
      var v = 0;
      for (var shift = 0; at < d.length && shift < 64; shift += 7) {
        final b = d[at++];
        v |= (b & 0x7f) << shift;
        if (b & 0x80 == 0) return (v, at);
      }
      return null;
    }

    var i = 0;
    while (i < d.length) {
      final tag = varint(i);
      if (tag == null) return null;
      i = tag.$2;
      switch (tag.$1 & 7) {
        case 0:
          final v = varint(i);
          if (v == null) return null;
          if (tag.$1 >> 3 == field) return v.$1;
          i = v.$2;
        case 1:
          i += 8;
        case 2:
          final len = varint(i);
          if (len == null) return null;
          i = len.$2 + len.$1;
        case 5:
          i += 4;
        default:
          return null;
      }
    }
    return null;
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

  /// Track starts of a 0x06 detail page, as u32 Unix seconds, one per
  /// distinct embedded timestamp. A page with more than one is ambiguous.
  static Set<int> detailTrackStarts(Uint8List raw) => {
    for (final millis in _detailTimestamps(raw)) millis ~/ 1000,
  };

  static DateTime? _lastWorkoutDetailTime(Uint8List raw) {
    DateTime? last;
    for (final millis in _detailTimestamps(raw)) {
      final timestamp = DateTime.fromMillisecondsSinceEpoch(
        millis,
        isUtc: true,
      );
      if (last == null || timestamp.isAfter(last)) last = timestamp;
    }
    return last;
  }

  /// Validated millisecond timestamps of every detail blob in [raw].
  static Iterable<int> _detailTimestamps(Uint8List raw) sync* {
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
      yield millis;
    }
  }

  static bool _matches(Uint8List raw, int offset, List<int> marker) {
    for (var index = 0; index < marker.length; index++) {
      if (raw[offset + index] != marker[index]) return false;
    }
    return true;
  }
}
