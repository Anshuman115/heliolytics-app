import 'dart:typed_data';

import 'package:heliolytics/app/data/models/strap_auth_info.dart';

const int strapAuthInfoEndpoint = 0x0082;
const List<int> strapAuthInfoRequest = <int>[0x00];
const Duration strapAuthInfoTimeout = Duration(seconds: 15);

/// Decodes unencrypted `10 00 01 ...` authorization info from endpoint 0x0082.
StrapAuthInfo? parseStrapAuthInfo(Uint8List payload) {
  if (payload.length < 10 ||
      payload[0] != 0x10 ||
      payload[1] != 0x00 ||
      payload[2] != 0x01) {
    return null;
  }
  final boundCount = payload[8];
  if (payload.length < 10 + boundCount) return null;
  return StrapAuthInfo(
    version: payload[3],
    apiLevel: payload[4] | (payload[5] << 8),
    allowLocalBinding: payload[6],
    supportsPrepareBind: payload[7] != 0,
    boundAppIds: List<int>.unmodifiable(payload.sublist(9, 9 + boundCount)),
    supportsDeviceReady: payload[9 + boundCount] != 0,
    newBindingProcedure: payload.length >= 11 + boundCount
        ? payload[10 + boundCount] != 0
        : null,
    unbindToSystemCleaningPage: payload.length >= 12 + boundCount
        ? payload[11 + boundCount] != 0
        : null,
  );
}
