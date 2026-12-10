import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:heliolytics/app/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/app/data/services/strap/link/live_hr_bpm.dart';

const int liveHrControlEndpoint = 0x001d;
const List<int> liveHrStartCommand = [0x04, 0x01];
const List<int> liveHrContinueCommand = [0x04, 0x02];
const List<int> liveHrStopCommand = [0x04, 0x00];

/// Delay between keepalives. The next one is scheduled only after the previous
/// send finishes, so a stalled write cannot queue them up.
const Duration liveHrKeepaliveDelay = Duration(seconds: 10);

/// Real-time HR via endpoint 0x001d + standard BLE Heart Rate Measurement notify.
///
/// The stream owns its whole lifecycle: [start] rolls back a half-finished
/// start, and [stop] cancels the notification listener and keepalive before
/// sending the stop command. A stop is never written over a closed link.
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
  _LiveHrRun? _active;
  bool _running = false;
  int _run = 0;

  /// Whether the strap stream is set up and samples are accepted.
  bool get isRunning => _running;

  void onEndpointPayload(int endpoint, Uint8List payload) {
    if (endpoint != liveHrControlEndpoint) return;
    final hex =
        payload.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    log('← live HR ack (${payload.length}B): $hex');
  }

  /// Throws when the strap exposes no heart-rate characteristic, when the
  /// start is cancelled, or when the notification subscription fails. A throw
  /// leaves nothing running.
  Future<void> start() async {
    if (_running) return;
    final char = hrChar;
    if (char == null) {
      log('✗ live HR char not found');
      throw StateError('Strap has no heart-rate characteristic');
    }
    final run = _LiveHrRun();
    _active = run;
    final token = ++_run;
    _running = true;
    try {
      log('→ live HR start');
      await comms.send(
        liveHrControlEndpoint,
        Uint8List.fromList(liveHrStartCommand),
      );
      run.startSent = true;
      _throwIfSuperseded(token);
      run.notifyRequested = true;
      await char.setNotifyValue(true);
      _throwIfSuperseded(token);
      _hrSub = char.onValueReceived.listen((v) => _onHrNotify(token, v));
      _scheduleKeepalive(token);
      run.settled.complete();
      log('✓ live HR streaming');
    } catch (e) {
      if (token != _run) {
        // A stop already reset the shared fields and waits for this attempt to
        // settle before it decides whether the strap needs a stop.
        await _sendStop(run);
        run.settled.complete();
        throw const LiveHrStartCancelled();
      }
      _running = false;
      _keepalive?.cancel();
      _keepalive = null;
      unawaited(_hrSub?.cancel());
      _hrSub = null;
      _active = null;
      await _sendStop(run);
      run.settled.complete();
      log('✗ live HR start failed: $e');
      rethrow;
    }
  }

  void _throwIfSuperseded(int token) {
    if (token != _run) throw const LiveHrStartCancelled();
  }

  Future<void> _sendStop(_LiveHrRun run) async {
    if (run.stopSent) return;
    run.stopSent = true;
    if (comms.isClosed) {
      log('• live HR link closed — no stop sent');
      return;
    }
    if (run.startSent) {
      try {
        await comms.send(
          liveHrControlEndpoint,
          Uint8List.fromList(liveHrStopCommand),
        );
      } catch (e) {
        log('• live HR stop failed: $e');
      }
    }
    final char = hrChar;
    if (run.notifyRequested && char != null) {
      run.notifyRequested = false;
      try {
        await char.setNotifyValue(false);
      } catch (e) {
        log('• live HR notify off failed: $e');
      }
    }
  }

  void _scheduleKeepalive(int token) {
    _keepalive?.cancel();
    if (!_running || token != _run) return;
    _keepalive = Timer(liveHrKeepaliveDelay, () {
      unawaited(_sendContinue(token));
    });
  }

  Future<void> _sendContinue(int token) async {
    if (!_running || token != _run) return;
    try {
      await comms.send(
        liveHrControlEndpoint,
        Uint8List.fromList(liveHrContinueCommand),
      );
    } catch (e) {
      if (token == _run) log('• live HR keepalive failed: $e');
    }
    if (!_running || token != _run) return;
    _scheduleKeepalive(token);
  }

  void _onHrNotify(int token, List<int> value) {
    if (!_running || token != _run) return;
    final bpm = bpmFromGattNotify(value);
    if (bpm == null) return;
    _bpmController.add(bpm);
  }

  /// Cancels the notification listener and keepalive, then stops the strap
  /// stream. Safe to call from any state, including while [start] awaits.
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _run++;
    final run = _active;
    _active = null;
    _keepalive?.cancel();
    _keepalive = null;
    unawaited(_hrSub?.cancel());
    _hrSub = null;
    if (run != null) {
      await run.settled.future;
      await _sendStop(run);
    }
    log('• live HR stopped');
  }

  void dispose() {
    unawaited(stop());
    unawaited(_bpmController.close());
  }
}

/// The strap-side setup one [LiveHrStream.start] attempt has performed.
class _LiveHrRun {
  /// Completes once [LiveHrStream.start] returned or threw, so [stop] can wait
  /// for a half-finished attempt before it sends the stop command.
  final Completer<void> settled = Completer<void>();
  bool startSent = false;
  bool notifyRequested = false;
  bool stopSent = false;
}

/// Raised to [start]'s caller when a newer stop or start superseded it.
class LiveHrStartCancelled implements Exception {
  const LiveHrStartCancelled();
}
