import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/huami_time.dart';

void main() {
  test('empty activity response does not invent a start timestamp', () {
    final response = _startReply(expected: 0);

    final parsed = HuamiTime.parseStartDate(response);

    expect(parsed?.expected, 0);
    expect(parsed?.start, isNull);
  });

  test('the IST reply of the June capture decodes to UTC', () {
    // Research/06 section 2b: header 11:16 local, tz byte 22 (+05:30).
    final parsed = HuamiTime.parseStartDate(
      Uint8List.fromList([
        0x10, 0x01, 0x01, 0x4f, 0x00, 0x00, 0x00,
        0xea, 0x07, 0x06, 0x15, 0x0b, 0x10, 0x00, 0x16,
      ]),
    );

    expect(parsed?.expected, 79);
    expect(parsed?.start, DateTime.utc(2026, 6, 21, 5, 46));
  });

  test('offset +22 quarter-hours is IST', () {
    final parsed = HuamiTime.parseStartDate(_startReply(tz: 22));

    expect(parsed?.start, DateTime.utc(2026, 6, 21, 5, 46));
  });

  test('offset 0 keeps the wall clock as UTC', () {
    final parsed = HuamiTime.parseStartDate(_startReply(tz: 0));

    expect(parsed?.start, DateTime.utc(2026, 6, 21, 11, 16));
  });

  test('a negative offset is added back to the wall clock', () {
    final parsed = HuamiTime.parseStartDate(_startReply(tz: -22));

    expect(parsed?.start, DateTime.utc(2026, 6, 21, 16, 46));
  });

  test('the offset is not range checked', () {
    // 100 quarter-hours = +25 h, outside any real zone, applied as given.
    final parsed = HuamiTime.parseStartDate(_startReply(tz: 100));

    expect(parsed?.start, DateTime.utc(2026, 6, 20, 10, 16));
  });

  test('a START carries the local second in byte 6', () {
    final out = HuamiTime.fromDateTime(DateTime(2026, 6, 21, 11, 16, 42));

    expect(out[5], 16);
    expect(out[6], 42);
  });

  test('a reply without the offset byte is malformed', () {
    final parsed = HuamiTime.parseStartDate(_startReply().sublist(0, 14));

    expect(parsed, isNull);
  });
}

/// START reply `10 01 01`, expected u32, year u16, month, day, hour, minute,
/// second, tz i8; header 2026-06-21 11:16 local.
Uint8List _startReply({int expected = 1, int tz = 22}) {
  final out = Uint8List(15);
  final bd = ByteData.sublistView(out);
  out[0] = 0x10;
  out[1] = 0x01;
  out[2] = 0x01;
  bd.setUint32(3, expected, Endian.little);
  bd.setUint16(7, 2026, Endian.little);
  out[9] = 6;
  out[10] = 21;
  out[11] = 11;
  out[12] = 16;
  out[13] = 0;
  out[14] = tz & 0xff;
  return out;
}
