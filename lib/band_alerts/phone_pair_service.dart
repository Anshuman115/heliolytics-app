import 'dart:convert';

import 'package:heliolytics/strap/link/band_link.dart';

const int phonePairEndpoint = 0x000b;
const int phonePairCapsRequest = 0x01;
const int phonePairStartCmd = 0x05;
const int phonePairEnabledSetCmd = 0x08;

/// Phone pairing on endpoint 0x000b.
class PhonePairService {
  final void Function(String) log;
  PhonePairService({required this.log});

  /// Throws when any command cannot be sent.
  Future<void> initialize(BandLink link, {required String bluetoothName}) async {
    log('→ phone pair init');
    await _send(link, [phonePairCapsRequest]);
    await _delay();
    final name = utf8.encode(bluetoothName);
    await _send(link, [phonePairStartCmd, ...name, 0x00]);
    await _delay();
    await _send(link, [phonePairEnabledSetCmd, 0x01, 0x01, 0x01]);
    log('✓ phone pair commands sent');
  }

  Future<void> _send(BandLink link, List<int> payload) async {
    final ok = await link.sendEndpointPayload(
      phonePairEndpoint,
      payload,
      encrypt: true,
    );
    if (!ok) throw StateError('phone pair send failed');
  }

  /// Pacing the strap needs between consecutive pairing commands.
  Future<void> _delay() =>
      Future<void>.delayed(const Duration(milliseconds: BandLink.endpointWriteGapMs));
}
