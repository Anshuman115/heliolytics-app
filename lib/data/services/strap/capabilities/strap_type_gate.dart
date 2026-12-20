import 'strap_advertised_types.dart';
import 'strap_feature_bits.dart';

/// Record type to the group 2 bits that must all be set for that type to be
/// requested. A type missing from this map has no gate bit of its own.
const Map<int, List<int>> featureGateBits = {
  0x13: [3],
  0x12: [3],
  0x25: [4],
  0x26: [4, 21],
  0x27: [4, 21],
  0x2C: [40],
  0x3A: [49],
  0x3B: [50],
  0x3D: [52],
  0x46: [62],
  0x48: [65],
  0x49: [66],
  0x4A: [68],
};

/// Group 2 bit 10. When it is set the strap does not want type 0x3B
/// requested, even if bit 50 is set.
const int skip0x3bBit = 10;

/// Whether record type [code] should be requested from the strap.
///
/// A type is skipped only when the strap positively says it lacks it: either
/// the strap sent an advertised type list that does not name the type, or it
/// reported group 2 and one of the type's gate bits is clear. A missing or
/// failed query leaves [bits] or [advertised] null, and in that case every
/// known type is requested.
bool shouldRequestType(
  int code, {
  StrapFeatureBits? bits,
  StrapAdvertisedTypes? advertised,
}) {
  if (advertised != null && !advertised.advertises(code)) return false;

  if (bits != null && bits.hasGroup(2)) {
    if (code == 0x3B && bits.bit(2, skip0x3bBit) == true) return false;

    final gate = featureGateBits[code];
    if (gate != null && gate.any((index) => bits.bit(2, index) == false)) {
      return false;
    }
  }

  return true;
}
