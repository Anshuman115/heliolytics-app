import 'dart:typed_data';

/// Huami 8-byte time encoding used by the activity-fetch start command,
/// and the parser for the device's start-date metadata reply.
/// Bytes: year(u16 LE) month day hour minute second tz(15-min units).
class HuamiTime {
  /// Quarter-hours to seconds for the signed tz byte.
  static const int _secondsPerQuarterHour = 900;

  static Uint8List fromDateTime(DateTime dt) {
    final local = dt.toLocal();
    final tzUnits = (local.timeZoneOffset.inMinutes ~/ 15) & 0xFF;
    final out = Uint8List(8);
    final bd = ByteData.sublistView(out);
    bd.setUint16(0, local.year, Endian.little);
    out[2] = local.month;
    out[3] = local.day;
    out[4] = local.hour;
    out[5] = local.minute;
    out[6] = local.second;
    out[7] = tzUnits;
    return out;
  }

  /// Parse the control reply to the start command:
  /// [0x10, 0x01, status, expected(u32 LE @3), year(u16 @7), mon, day, hr,
  /// min, sec, tz(i8 @14)].
  ///
  /// The date and time fields are the strap's wall clock and byte 14 is its
  /// UTC offset in signed quarter-hours. The epoch reads the wall clock as UTC
  /// and removes that offset, applied without a range check.
  static ({int expected, DateTime? start})? parseStartDate(Uint8List d) {
    if (d.length < 15) return null;
    final expected = ByteData.sublistView(d, 3, 7).getUint32(0, Endian.little);
    if (expected == 0) return (expected: 0, start: null);
    final year = ByteData.sublistView(d, 7, 9).getUint16(0, Endian.little);
    final wallSec =
        DateTime.utc(
          year,
          d[9],
          d[10],
          d[11],
          d[12],
          d[13],
        ).millisecondsSinceEpoch ~/
        1000;
    final start = DateTime.fromMillisecondsSinceEpoch(
      (wallSec - d[14].toSigned(8) * _secondsPerQuarterHour) * 1000,
      isUtc: true,
    );
    return (expected: expected, start: start);
  }
}
