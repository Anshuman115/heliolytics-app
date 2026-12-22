import 'dart:typed_data';

/// Endpoint that answers the history version request.
const int historyVersionEndpoint = 0x004b;

/// Payload of the history version request: `00` on endpoint `0x004B` when the
/// endpoint list names it, otherwise `00` on the control characteristic
/// `0004`.
const List<int> historyVersionRequest = [0x00];

/// The record types the strap advertises in its history version reply.
///
/// Reply layout: bytes 0 to 2 are `10 00 01`, byte 3 is the version, byte 4 is
/// a flag, bytes 5 and 6 are the entry count u16 little endian, then one 2-byte
/// entry per record type: the type u8 followed by a flag u8.
class StrapAdvertisedTypes {
  StrapAdvertisedTypes._(this.version, this.flag, this.types, this.raw)
    : _types = types.toSet();

  final int version;

  /// Meaning not established; kept as the raw byte.
  final int flag;

  /// Record type bytes in the order the reply gave them.
  final List<int> types;

  /// The reply exactly as received, for the probe upload.
  final Uint8List raw;

  final Set<int> _types;

  /// Whether the strap advertises [type].
  bool advertises(int type) => _types.contains(type);

  /// Parses one reply. Null when the prefix is not `10 00 01` or the reply is
  /// shorter than the kind count needs. Bytes after the last entry are kept in
  /// [raw] and ignored.
  static StrapAdvertisedTypes? fromReply(Uint8List reply) {
    if (reply.length < 3) return null;
    if (reply[0] != 0x10 || reply[1] != 0x00 || reply[2] != 0x01) return null;
    if (reply.length < 7) return null;
    final version = reply[3];
    final flag = reply[4];
    final count = reply[5] | reply[6] << 8;
    if (reply.length < 7 + count * 2) return null;
    final types = <int>[];
    for (var i = 0; i < count; i++) {
      types.add(reply[7 + i * 2]);
    }
    return StrapAdvertisedTypes._(
      version,
      flag,
      List.unmodifiable(types),
      reply,
    );
  }
}
