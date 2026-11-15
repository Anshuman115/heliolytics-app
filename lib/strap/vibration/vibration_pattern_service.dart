import 'dart:typed_data';

import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

const int vibrationPatternEndpoint = 0x0018;
const int vibrationPatternSetCmd = 0x03;
const int vibrationPatternPlayNow = 0x01;
const int vibrationTypeAppAlerts = 0x00;
const int vibrationTypeIncomingCall = 0x01;

class VibrationPatternService {
  final void Function(String) log;
  VibrationPatternService({required this.log});

  /// Throws when a send fails.
  Future<void> pushDefaults(BandLink link) async {
    log('→ vibration patterns');
    final patterns = <(int type, VibrationPattern pattern)>[
      (vibrationTypeAppAlerts, VibrationPattern.appAlertsDefault),
      (vibrationTypeIncomingCall, VibrationPattern.callDefault),
    ];
    for (final (type, pattern) in patterns) {
      await link.sendEndpointPayload(
        vibrationPatternEndpoint,
        _encode(type, pattern),
        encrypt: true,
      );
      // Pacing the strap needs between consecutive pattern writes.
      await Future<void>.delayed(
        const Duration(milliseconds: BandLink.endpointWriteGapMs),
      );
    }
    log('✓ vibration patterns sent');
  }

  /// Plays a pattern immediately (Gadgetbridge "try vibration", byte 4 = 1).
  /// Throws when the send fails.
  Future<void> buzz(
    BandLink link, {
    required int type,
    required VibrationPattern pattern,
  }) async {
    log('→ vibration pattern buzz type=0x${type.toRadixString(16)}');
    await link.sendEndpointPayload(
      vibrationPatternEndpoint,
      _encode(type, pattern, play: true),
      encrypt: true,
    );
    log('✓ pattern buzz sent');
  }

  List<int> _encode(int type, VibrationPattern pattern, {bool play = false}) {
    final buf = BytesBuilder();
    buf.addByte(vibrationPatternSetCmd);
    buf.addByte(type);
    buf.addByte(0x01); // custom pattern
    buf.addByte(play ? vibrationPatternPlayNow : 0x00);
    buf.addByte(pattern.onOffMs.length ~/ 2);
    final bd = ByteData(2);
    for (final ms in pattern.onOffMs) {
      bd.setUint16(0, ms, Endian.little);
      buf.add(bd.buffer.asUint8List());
    }
    return buf.toBytes();
  }
}
