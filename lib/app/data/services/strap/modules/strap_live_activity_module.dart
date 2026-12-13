import 'dart:typed_data';

import 'package:heliolytics/app/data/models/strap_live_activity.dart';

const int strapLiveActivityEndpoint = 0x0016;
const List<int> strapLiveActivityQueryRequest = <int>[0x03];
const List<int> strapLiveActivityNotifyOnRequest = <int>[0x05, 0x01];
const List<int> strapLiveActivityNotifyOffRequest = <int>[0x05, 0x00];

/// Decodes a live-activity reply (`04 01 <record>`) or push (`07 <record>`).
StrapLiveActivity? parseStrapLiveActivity(Uint8List payload) {
  final int start;
  if (payload.length >= 7 && payload[0] == 0x04 && payload[1] == 0x01) {
    start = 2;
  } else if (payload.length >= 6 && payload[0] == 0x07) {
    start = 1;
  } else {
    return null;
  }

  var offset = start;
  final flags = payload[offset++];
  if (offset + 4 > payload.length) return null;
  final steps = _readUint32(payload, offset);
  offset += 4;

  int? running;
  if ((flags & 0x01) != 0) {
    if (offset + 4 > payload.length) return null;
    running = _readUint32(payload, offset);
    offset += 4;
  }

  int? walking;
  if ((flags & 0x02) != 0) {
    if (offset + 4 > payload.length) return null;
    walking = _readUint32(payload, offset);
    offset += 4;
  }

  int? distanceMeters;
  if ((flags & 0x04) != 0) {
    if (offset + 4 > payload.length) return null;
    distanceMeters = _readUint32(payload, offset);
    offset += 4;
  }

  int? caloriesKcal;
  if ((flags & 0x08) != 0) {
    if (offset + 4 > payload.length) return null;
    caloriesKcal = _readUint32(payload, offset);
    offset += 4;
  }

  Uint8List? gaitRaw;
  if ((flags & 0x10) != 0) {
    gaitRaw = Uint8List.fromList(payload.sublist(offset));
  }

  return StrapLiveActivity(
    flags: flags,
    steps: steps,
    running: running,
    walking: walking,
    distanceMeters: distanceMeters,
    caloriesKcal: caloriesKcal,
    gaitRaw: gaitRaw,
  );
}

int _readUint32(Uint8List bytes, int offset) =>
    ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, Endian.little);
