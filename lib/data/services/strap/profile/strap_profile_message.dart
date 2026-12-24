import 'dart:convert';
import 'dart:typed_data';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';

const int strapProfileEndpoint = 0x0017;

/// The strap keeps an owner id; this app has one owner and never changes it.
const int _ownerId = 1;

/// The strap refuses a profile with an empty name.
const String _defaultName = 'Heliolytics';

/// The profile as the strap takes it; null while birth date, sex, height or
/// weight is missing.
Uint8List? encodeStrapProfile(UserProfileDetails profile) {
  final UserProfileDetails(:birthDate, :sex, :heightCm, :weightKg) = profile;
  if (birthDate == null ||
      sex == null ||
      heightCm == null ||
      weightKg == null) {
    return null;
  }
  final fixed = ByteData(22)
    ..setUint32(0, 0x00074f01, Endian.little)
    ..setUint8(4, 0)
    ..setUint16(5, birthDate.year, Endian.little)
    ..setUint8(7, birthDate.month)
    ..setUint8(8, birthDate.day)
    ..setUint8(9, sex == UserProfile.male ? 0 : 1)
    ..setUint16(10, heightCm.round(), Endian.little)
    ..setUint16(12, (weightKg * 200).round(), Endian.little)
    ..setUint32(14, _ownerId, Endian.little);
  final name = profile.name?.trim() ?? '';
  return Uint8List.fromList([
    ...fixed.buffer.asUint8List(),
    ...utf8.encode('unknown'),
    0x00,
    0x09,
    ...utf8.encode(name.isEmpty ? _defaultName : name),
    0x00,
  ]);
}

bool isStrapProfileReply(Uint8List reply) =>
    reply.length >= 2 && reply[0] == 0x02;
