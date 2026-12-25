import 'dart:typed_data';

import 'package:heliolytics/data/models/strap_health_event.dart';

/// First byte of a health alert push on endpoint 0x001D.
const int strapHealthEventPush = 0x0d;

const int _length = 10;

/// `0D type timestamp:u32le value:u32le`, or null for anything else.
StrapHealthEvent? parseStrapHealthEvent(
  Uint8List payload, {
  required DateTime receivedAt,
}) {
  if (payload.length < _length || payload[0] != strapHealthEventPush) {
    return null;
  }
  final type = StrapHealthEventType.fromCode(payload[1]);
  if (type == null) return null;
  final data = ByteData.sublistView(payload);
  return StrapHealthEvent(
    timestamp: data.getUint32(2, Endian.little),
    type: type,
    value: data.getUint32(6, Endian.little),
    receivedAt: receivedAt.toUtc(),
  );
}
