import 'dart:typed_data';

/// Endpoint that answers the feature bits request. Ask with `01`, which
/// answers `02 <blob>`; an unsolicited push is `03 <blob>`.
const int strapFeatureEndpoint = 0x0028;

/// Feature bits a strap reports about itself.
///
/// The blob layout is: byte 0 is a version (u8), byte 1 is a mask (u8). Every
/// mask bit that is set is followed, in the order 0x01, 0x02, 0x04, 0x08,
/// 0x10, by one length byte (u8) and then that many bytes holding the group's
/// block. Mask bit 0x01 means group 1, 0x02 means group 2, 0x04 means group 3,
/// 0x08 means group 4 (the algorithm block) and 0x10 means group 5. Groups a
/// mask does not name are absent and have no bytes at all.
///
/// Bits inside a group are read little endian: index 0 is bit 0 of the first
/// byte, index 8 is bit 0 of the second byte, and so on.
class StrapFeatureBits {
  StrapFeatureBits._(this.version, this.mask, this.raw, this._groups);

  /// Parses [blob], or returns null when the blob is shorter than the two
  /// header bytes or when any named block runs past the end of the blob.
  static StrapFeatureBits? fromBlob(Uint8List blob) {
    if (blob.length < 2) return null;

    final version = blob[0];
    final mask = blob[1];
    final groups = <int, Uint8List>{};
    var offset = 2;

    for (var group = 1; group <= 5; group++) {
      final bit = 1 << (group - 1);
      if (mask & bit == 0) continue;
      if (offset >= blob.length) return null;
      final length = blob[offset++];
      if (offset + length > blob.length) return null;
      groups[group] = Uint8List.sublistView(blob, offset, offset + length);
      offset += length;
    }

    return StrapFeatureBits._(version, mask, blob, groups);
  }

  /// Blob format version from byte 0.
  final int version;

  /// Group mask from byte 1.
  final int mask;

  /// The bytes this instance was parsed from.
  final Uint8List raw;

  /// Group number to that group's block. A group the mask does not name is
  /// missing from the map.
  final Map<int, Uint8List> _groups;

  /// Whether the mask names [group].
  bool hasGroup(int group) {
    if (group < 1 || group > 5) return false;
    return mask & (1 << (group - 1)) != 0;
  }

  /// Bit [index] of [group], or null when the mask does not name that group.
  /// Reads the group's block little endian, lowest bit first. An index past
  /// the end of the block is false.
  bool? bit(int group, int index) {
    if (!hasGroup(group)) return null;
    if (index < 0) return false;
    final block = _groups[group]!;
    final byte = index >> 3;
    if (byte >= block.length) return false;
    return block[byte] & (1 << (index & 7)) != 0;
  }

  /// Size in bytes of one activity record, or null when group 4 is absent or
  /// shorter than one entry. Group 4 holds u16 little endian values and entry
  /// 0 carries the size. Values of 4 or less fall back to 4.
  int? get activityRecordSize {
    final block = _groups[4];
    if (block == null || block.length < 2) return null;
    final size = block[0] | (block[1] << 8);
    return size <= 4 ? 4 : size;
  }
}
