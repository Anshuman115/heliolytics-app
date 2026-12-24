import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/link/band_link.dart';

/// Messages read past before a reply counts as missing.
const int _maxOtherMessages = 10;

/// Sends one encrypted [payload] and returns the first message [isReply]
/// accepts, or null when none came. Other messages on the endpoint are skipped.
Future<Uint8List?> strapExchange(
  BandLink link,
  int endpoint,
  List<int> payload, {
  required bool Function(Uint8List) isReply,
  Duration timeout = const Duration(seconds: 4),
}) async {
  var next = link.awaitEndpointPayload(endpoint, timeout: timeout);
  await link.sendEndpointPayload(endpoint, payload, encrypt: true);
  for (var i = 0; i < _maxOtherMessages; i++) {
    final reply = await next;
    if (reply == null || reply.isEmpty) return null;
    if (isReply(reply)) return reply;
    next = link.awaitEndpointPayload(endpoint, timeout: timeout);
  }
  return null;
}
