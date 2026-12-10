import 'dart:typed_data';

/// Endpoint that carries the strap clock write.
const int strapClockEndpoint = 0x0047;

/// Encodes the clock write payload: command byte 0x05 followed by the 11 byte
/// date and time struct. The fields of [local] are used as given.
Uint8List encodeStrapClockWrite(
  DateTime local, {
  required int tzQuarterHours,
  required bool dst,
}) {
  final out = Uint8List(12);
  out[0] = 0x05;
  final bd = ByteData.sublistView(out);
  bd.setUint16(1, local.year, Endian.little);
  out[3] = local.month;
  out[4] = local.day;
  out[5] = local.hour;
  out[6] = local.minute;
  out[7] = local.second;
  // Dart weekday is 1 = Monday ... 7 = Sunday; the strap uses 0 = Sunday.
  out[8] = local.weekday % 7;
  out[9] = local.millisecond ~/ 4;
  out[10] = dst ? 0x08 : 0x00;
  out[11] = tzQuarterHours & 0xFF;
  return out;
}

/// Encodes the clock write payload from the phone time zone.
Uint8List encodePhoneClockWrite(DateTime now) {
  final local = now.toLocal();
  // The DST hint and flag are not sent until the time module version can be
  // read (decision 2026-12-10).
  return encodeStrapClockWrite(
    local,
    tzQuarterHours: local.timeZoneOffset.inMinutes ~/ 15,
    dst: false,
  );
}

/// True when [reply] is exactly the clock set acknowledgement `06 01`.
bool isClockSetReply(Uint8List reply) =>
    reply.length == 2 && reply[0] == 0x06 && reply[1] == 0x01;
