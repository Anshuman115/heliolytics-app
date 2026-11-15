import 'dart:typed_data';

import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

/// Vibration patterns (endpoint 0x0018, encrypted).
const int vibrationPatternEndpoint = 0x0018;
const int vibrationPatternSetCmd = 0x03;
const int vibrationPatternTestBuzz = 0x01;
const int vibrationTypeAppAlerts = 0x00;
const int vibrationTypeIncomingCall = 0x01;

/// Pushes custom vibration patterns on endpoint 0x0018.
class VibrationPatternService {
  final void Function(String) log;
  VibrationPatternService({required this.log});

  Future<bool> pushDefaults(BandLink link) async {
    log('→ vibration patterns');
    final patterns = <(int type, VibrationPattern pattern)>[
      (vibrationTypeAppAlerts, VibrationPattern.appAlertsDefault),
      (vibrationTypeIncomingCall, VibrationPattern.callDefault),
    ];
    for (final (type, pattern) in patterns) {
      final ok = await link.sendEndpointPayload(
        vibrationPatternEndpoint,
        _encode(type, pattern),
        encrypt: true,
      );
      if (!ok) return false;
      // Pacing the strap needs between consecutive pattern writes.
      await Future<void>.delayed(
        const Duration(milliseconds: BandLink.endpointWriteGapMs),
      );
    }
    log('✓ vibration patterns sent');
    return true;
  }

  /// Plays a pattern immediately (Gadgetbridge "try vibration", byte 4 = 1).
  /// Throws when the send fails.
  Future<void> testBuzz(
    BandLink link, {
    required int type,
    required VibrationPattern pattern,
  }) async {
    log('→ vibration pattern test type=0x${type.toRadixString(16)}');
    final ok = await link.sendEndpointPayload(
      vibrationPatternEndpoint,
      _encode(type, pattern, test: true),
      encrypt: true,
    );
    if (!ok) {
      log('✗ pattern test failed');
      throw StateError('Pattern test send failed');
    }
    log('✓ pattern test sent');
  }

  List<int> _encode(int type, VibrationPattern pattern, {bool test = false}) {
    final buf = BytesBuilder();
    buf.addByte(vibrationPatternSetCmd);
    buf.addByte(type);
    buf.addByte(0x01); // custom pattern
    buf.addByte(test ? vibrationPatternTestBuzz : 0x00);
    buf.addByte(pattern.onOffMs.length ~/ 2);
    final bd = ByteData(2);
    for (final ms in pattern.onOffMs) {
      bd.setUint16(0, ms, Endian.little);
      buf.add(bd.buffer.asUint8List());
    }
    return buf.toBytes();
  }
}
