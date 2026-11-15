import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:heliolytics/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/strap/live_hr/live_hr_bpm.dart';

/// ZeppOS encrypted endpoint for live HR control (0x001d).
const int liveHrControlEndpoint = 0x001d;
const List<int> liveHrStartCommand = [0x04, 0x01];
const List<int> liveHrContinueCommand = [0x04, 0x02];
const List<int> liveHrStopCommand = [0x04, 0x00];
const int liveHrKeepaliveIntervalSec = 1;

/// Real-time HR via endpoint 0x001d + standard BLE Heart Rate Measurement notify.
class LiveHrStream {
  LiveHrStream({
    required this.comms,
    required this.hrChar,
    required this.log,
  });

  final EncryptedEndpoint comms;
  final BluetoothCharacteristic? hrChar;
  final void Function(String) log;

  final _bpmController = StreamController<int>.broadcast();
  Stream<int> get bpmStream => _bpmController.stream;

  StreamSubscription<List<int>>? _hrSub;
  Timer? _keepalive;
  bool _running = false;

  void onEndpointPayload(int endpoint, Uint8List payload) {
    if (endpoint != liveHrControlEndpoint) return;
    final hex =
        payload.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    log('← live HR ack (${payload.length}B): $hex');
  }

  /// Throws when the strap exposes no heart-rate characteristic.
  Future<void> start() async {
    if (_running) return;
    final char = hrChar;
    if (char == null) {
      log('✗ live HR char not found');
      throw StateError('Strap has no heart-rate characteristic');
    }
    log('→ live HR start');
    await comms.send(
      liveHrControlEndpoint,
      Uint8List.fromList(liveHrStartCommand),
    );
    await char.setNotifyValue(true);
    _hrSub = char.onValueReceived.listen(_onHrNotify);
    _keepalive = Timer.periodic(
      const Duration(seconds: liveHrKeepaliveIntervalSec),
      (_) => _sendContinue(),
    );
    _running = true;
    log('✓ live HR streaming');
  }

  Future<void> _sendContinue() async {
    if (!_running) return;
    try {
      await comms.send(
        liveHrControlEndpoint,
        Uint8List.fromList(liveHrContinueCommand),
      );
    } catch (e) {
      log('• live HR keepalive failed: $e');
    }
  }

  void _onHrNotify(List<int> value) {
    final bpm = bpmFromGattNotify(value);
    if (bpm == null) return;
    _bpmController.add(bpm);
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _keepalive?.cancel();
    _keepalive = null;
    await _hrSub?.cancel();
    _hrSub = null;
    try {
      await comms.send(
        liveHrControlEndpoint,
        Uint8List.fromList(liveHrStopCommand),
      );
      await hrChar?.setNotifyValue(false);
    } catch (e) {
      log('• live HR stop failed: $e');
    }
    log('• live HR stopped');
  }

  void dispose() {
    unawaited(stop());
    _bpmController.close();
  }
}
