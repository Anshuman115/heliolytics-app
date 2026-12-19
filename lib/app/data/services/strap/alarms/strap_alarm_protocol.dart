import 'dart:convert';
import 'dart:typed_data';

import 'package:heliolytics/app/data/models/strap_alarm.dart';

/// The strap's alarm endpoint.
const int strapAlarmEndpoint = 0x000F;

const int strapAlarmCapabilitiesRequest = 0x01;
const int strapAlarmCapabilitiesReply = 0x02;
const int strapAlarmAddRequest = 0x03;
const int strapAlarmAddReply = 0x04;
const int strapAlarmDeleteRequest = 0x05;
const int strapAlarmDeleteReply = 0x06;
const int strapAlarmModifyRequest = 0x07;
const int strapAlarmModifyReply = 0x08;
const int strapAlarmListRequest = 0x09;
const int strapAlarmListReply = 0x0A;
const int strapAlarmClearRequest = 0x0B;
const int strapAlarmClearReply = 0x0C;

/// The strap pushes this when its alarm list changed.
const int strapAlarmChangedPush = 0x0F;

/// The status byte of an accepted write.
const int strapAlarmAccepted = 0x01;

/// The strap's bytes cannot be read as the protocol says.
class StrapAlarmProtocolException implements Exception {
  const StrapAlarmProtocolException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every write carries one alarm.
const int _countByte = 0x01;

Uint8List alarmCapabilitiesRequest() =>
    Uint8List.fromList([strapAlarmCapabilitiesRequest]);

Uint8List alarmListRequest() => Uint8List.fromList([strapAlarmListRequest]);

Uint8List alarmClearRequest() => Uint8List.fromList([strapAlarmClearRequest]);

Uint8List alarmDeleteRequest(int index) =>
    Uint8List.fromList([strapAlarmDeleteRequest, _countByte, index]);

Uint8List alarmAddRequest(StrapAlarm alarm, StrapAlarmCapabilities caps) =>
    Uint8List.fromList([
      strapAlarmAddRequest,
      _countByte,
      ..._record(alarm, caps),
    ]);

Uint8List alarmModifyRequest(StrapAlarm alarm, StrapAlarmCapabilities caps) =>
    Uint8List.fromList([
      strapAlarmModifyRequest,
      _countByte,
      ..._record(alarm, caps),
    ]);

List<int> _record(StrapAlarm alarm, StrapAlarmCapabilities caps) => [
  if (caps.titles) ...[...utf8.encode(alarm.title), 0],
  alarm.flags,
  alarm.index,
  alarm.hour,
  alarm.minute,
  alarm.repeatMask & 0xFF,
  alarm.repeatMask >> 8 & 0xFF,
  alarm.repeatMask >> 16 & 0xFF,
  alarm.repeatMask >> 24 & 0xFF,
  alarm.source,
  alarm.smartWakeMinutes,
];

/// `02 version maxCount titleStatus [workday] [smart]`.
StrapAlarmCapabilities decodeAlarmCapabilities(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != strapAlarmCapabilitiesReply) {
    throw const StrapAlarmProtocolException('Malformed alarm capabilities');
  }
  final version = bytes[1];
  return StrapAlarmCapabilities(
    version: version,
    maxCount: bytes[2],
    titles: bytes[3] == 1,
    workday: version >= 2 && bytes.length > 4 && bytes[4] == 1,
    // Before version 3 smart wake is assumed; from 3 the strap must say so.
    smartWake: version < 3 || (bytes.length > 5 && bytes[5] == 1),
  );
}

/// `0A count record...`. Anything the protocol does not explain throws: a
/// list that cannot be read is never an empty list.
List<StrapAlarm> decodeAlarmList(Uint8List bytes, StrapAlarmCapabilities caps) {
  if (bytes.length < 2 || bytes[0] != strapAlarmListReply) {
    throw const StrapAlarmProtocolException('Malformed alarm list');
  }
  final count = bytes[1];
  final alarms = <StrapAlarm>[];
  final seen = <int>{};
  var offset = 2;
  for (var record = 0; record < count; record++) {
    var title = '';
    if (caps.titles) {
      final end = bytes.indexOf(0, offset);
      if (end < 0) {
        throw const StrapAlarmProtocolException(
          'Alarm title has no terminator',
        );
      }
      try {
        title = utf8.decode(bytes.sublist(offset, end));
      } on FormatException {
        throw const StrapAlarmProtocolException('Alarm title is not UTF-8');
      }
      offset = end + 1;
    }
    if (offset + 10 > bytes.length) {
      throw const StrapAlarmProtocolException('Alarm record is truncated');
    }
    final hour = bytes[offset + 2];
    final minute = bytes[offset + 3];
    if (hour > 23 || minute > 59) {
      throw const StrapAlarmProtocolException('Alarm time is out of range');
    }
    final index = bytes[offset + 1];
    if (!seen.add(index)) {
      throw const StrapAlarmProtocolException('Alarm slot listed twice');
    }
    alarms.add(
      StrapAlarm(
        title: title,
        flags: bytes[offset],
        index: index,
        hour: hour,
        minute: minute,
        repeatMask:
            bytes[offset + 4] |
            bytes[offset + 5] << 8 |
            bytes[offset + 6] << 16 |
            bytes[offset + 7] << 24,
        source: bytes[offset + 8],
        smartWakeMinutes: bytes[offset + 9],
      ),
    );
    offset += 10;
  }
  if (offset != bytes.length) {
    throw const StrapAlarmProtocolException('Alarm list has extra bytes');
  }
  return alarms;
}

/// The status byte of `04 01`, `06 01`, `08 01` or `0C 01`.
int decodeAlarmAck(Uint8List bytes, int opcode) {
  if (bytes.length != 2 || bytes[0] != opcode) {
    throw const StrapAlarmProtocolException('Malformed alarm acknowledgement');
  }
  return bytes[1];
}

String alarmHex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(' ');
