import 'dart:typed_data';

import 'package:heliolytics/app/data/models/strap_battery_status.dart';

const int strapBatteryEndpoint = 0x0029;
const List<int> strapBatteryVersionRequest = <int>[0x01];
const List<int> strapBatteryStatusRequest = <int>[0x03];
const Duration strapBatteryRetryDelay = Duration(seconds: 2);

const int _secondsPerQuarterHour = 900;

/// Decodes the `02 <version> [trickle] [solar]` battery module version reply.
StrapBatteryVersion? parseStrapBatteryVersion(Uint8List reply) {
  if (reply.length < 2 || reply[0] != 0x02) return null;
  return StrapBatteryVersion(
    version: reply[1],
    trickleCharge: reply.length >= 3 ? reply[2] != 0 : null,
    solarCharge: reply.length >= 4 ? reply[3] != 0 : null,
  );
}

/// Decodes a battery reply (`04`) or push (`05`) from endpoint 0x0029.
StrapBatteryStatus? parseStrapBatteryStatus(Uint8List payload) {
  if (payload.length < 3 || (payload[0] != 0x04 && payload[0] != 0x05)) {
    return null;
  }
  final flags = payload[1];
  final level = payload[2];
  var offset = 3;

  StrapChargeState? chargeState;
  if ((flags & 0x01) != 0) {
    if (offset + 1 > payload.length) return null;
    chargeState = switch (payload[offset++]) {
      0 => StrapChargeState.notCharging,
      1 => StrapChargeState.charging,
      2 => StrapChargeState.full,
      _ => null,
    };
  }

  DateTime? lastFullChargeAt;
  if ((flags & 0x02) != 0) {
    if (offset + 8 > payload.length) return null;
    lastFullChargeAt = _parseStrapWallTime(payload, offset);
    offset += 8;
  }

  DateTime? lastChargeAt;
  if ((flags & 0x04) != 0) {
    if (offset + 8 > payload.length) return null;
    lastChargeAt = _parseStrapWallTime(payload, offset);
    offset += 8;
  }

  int? lastChargeLevel;
  if ((flags & 0x08) != 0) {
    if (offset + 1 > payload.length) return null;
    lastChargeLevel = payload[offset++];
  }

  int? batteryLifeMinutes;
  if ((flags & 0x10) != 0) {
    if (offset + 4 > payload.length) return null;
    batteryLifeMinutes = ByteData.sublistView(
      payload,
      offset,
      offset + 4,
    ).getUint32(0, Endian.little);
    offset += 4;
  }

  int? chargeTimeMinutes;
  if ((flags & 0x20) != 0) {
    if (offset + 2 > payload.length) return null;
    chargeTimeMinutes = ByteData.sublistView(
      payload,
      offset,
      offset + 2,
    ).getUint16(0, Endian.little);
    offset += 2;
  }

  return StrapBatteryStatus(
    flags: flags,
    level: level,
    chargeState: chargeState,
    lastFullChargeAt: lastFullChargeAt,
    lastChargeAt: lastChargeAt,
    lastChargeLevel: lastChargeLevel,
    batteryLifeMinutes: batteryLifeMinutes,
    chargeTimeMinutes: chargeTimeMinutes,
  );
}

DateTime? _parseStrapWallTime(Uint8List bytes, int offset) {
  final year = ByteData.sublistView(
    bytes,
    offset,
    offset + 2,
  ).getUint16(0, Endian.little);
  final month = bytes[offset + 2];
  final day = bytes[offset + 3];
  if (year == 0 || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }
  final hour = bytes[offset + 4];
  final minute = bytes[offset + 5];
  final second = bytes[offset + 6];
  final tzUnits = bytes[offset + 7].toSigned(8);
  final wallSec =
      DateTime.utc(
        year,
        month,
        day,
        hour,
        minute,
        second,
      ).millisecondsSinceEpoch ~/
      1000;
  final utcSec = wallSec - tzUnits * _secondsPerQuarterHour;
  if (utcSec <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(utcSec * 1000, isUtc: true);
}
