import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

const int findDeviceStart = 0x03;
const int findDeviceStartAck = 0x04;
const int findDeviceStopFromPhone = 0x06;
const int findDeviceStoppedEvent = 0x07;
const Duration findDeviceMaxRun = Duration(seconds: 60);
const Duration findDeviceAckTimeout = Duration(seconds: 4);

/// Why the last Find command failed; the pages turn it into words.
enum FindDeviceFailure { notSupported, startFailed, stopFailed }

/// The strap's Find vibration on endpoint `0x001A`, for the Strap page and
/// Diagnostics.
///
/// Starts and stops run one at a time over the session service's motor lease.
/// The phone owns the 60 s limit. A stop asked while a start is in flight is
/// sent after it, so the last command on the link is always the stop. A drop
/// of the link clears the timer and [finding] without a send.
class FindDeviceService {
  FindDeviceService({
    required this.log,
    required BandSessionService band,
    this.maxRun = findDeviceMaxRun,
    this.ackTimeout = findDeviceAckTimeout,
  }) : _band = band {
    // Only a drop ends a run: a start on a strap that is not connected yet
    // publishes "not connected" while it opens the link.
    var connected = _band.snapshot.value.isConnected;
    _linkWatch = _band.snapshot.listen((state) {
      if (connected && !state.isConnected) _clear();
      // A new link makes the last failure old news.
      if (!connected && state.isConnected && !finding.value) {
        failure.value = null;
      }
      connected = state.isConnected;
    });
  }

  final void Function(String) log;
  final Duration maxRun;
  final Duration ackTimeout;
  final BandSessionService _band;

  /// True from the tap on Find until stop, the strap's `07`, the time limit,
  /// a failed start or a dropped link.
  final RxBool finding = false.obs;

  /// The last failure; cleared by the next [start] or a new link.
  final Rxn<FindDeviceFailure> failure = Rxn<FindDeviceFailure>();

  late final StreamSubscription<BandSessionSnapshot> _linkWatch;
  Timer? _timer;
  Future<void> _tail = Future<void>.value();
  int _epoch = 0;

  /// Starts the buzz. A second call while finding returns at once.
  Future<void> start() {
    if (finding.value) return _tail;
    _band.endOwnerHold();
    failure.value = null;
    finding.value = true;
    final epoch = ++_epoch;
    _timer = Timer(maxRun, () {
      log('• find device reached ${maxRun.inSeconds} s');
      unawaited(stop());
    });
    return _enqueue(() => _runStart(epoch));
  }

  /// Stops the buzz. Does nothing when not finding.
  Future<void> stop() {
    if (!finding.value) return _tail;
    _end();
    return _enqueue(_runStop);
  }

  /// Takes one payload from the find-device endpoint that no command waited
  /// for. `07` means the strap stopped by itself.
  void handleEvent(Uint8List payload) {
    log('← find device event ${_hex(payload)}');
    if (payload.isNotEmpty &&
        payload[0] == findDeviceStoppedEvent &&
        finding.value) {
      _end();
    }
  }

  void dispose() {
    unawaited(_linkWatch.cancel());
    _timer?.cancel();
  }

  void _clear() {
    if (!finding.value) return;
    log('• find device cleared: link closed');
    _end();
  }

  void _end() {
    _epoch++;
    _timer?.cancel();
    _timer = null;
    finding.value = false;
  }

  Future<void> _enqueue(Future<void> Function() task) =>
      _tail = _tail.then((_) => task());

  Future<void> _runStart(int epoch) async {
    // A stop or a closed link came first; there is nothing to start.
    if (epoch != _epoch) return;
    try {
      await _band.withLink<void>(BandSessionOp.motorProof, (link) async {
        if (!endpointListAllows(link.endpointList, findDeviceEndpoint)) {
          throw const _FindUnsupported();
        }
        link.onFindDevicePayload = handleEvent;
        final ack = link.awaitEndpointPayload(
          findDeviceEndpoint,
          timeout: ackTimeout,
        );
        log('→ find device start 03');
        await link.sendEndpointPayload(findDeviceEndpoint, const [
          findDeviceStart,
        ], encrypt: true);
        final reply = await ack;
        log('← find device start reply ${_hex(reply)}');
        if (reply == null ||
            reply.length < 2 ||
            reply[0] != findDeviceStartAck ||
            reply[1] != 0x01) {
          throw StateError('find device start was not acknowledged');
        }
      });
    } catch (error) {
      final unsupported = error is _FindUnsupported;
      log('✗ find device start failed: $error');
      // A stop asked meanwhile sends its own stop and owns the indicator.
      if (epoch != _epoch) return;
      _end();
      failure.value = unsupported
          ? FindDeviceFailure.notSupported
          : FindDeviceFailure.startFailed;
      // The strap may have started before the failure; make sure it stops.
      if (!unsupported) await _sendStop();
    }
  }

  Future<void> _runStop() async {
    if (!await _sendStop()) failure.value = FindDeviceFailure.stopFailed;
  }

  /// Sends the stop over the open link; true when sent or when there is no
  /// link to send on.
  Future<bool> _sendStop() async {
    if (!_band.snapshot.value.isConnected) return true;
    try {
      await _band.withLink<void>(BandSessionOp.motorProof, (link) async {
        log('→ find device stop 06');
        await link.sendEndpointPayload(findDeviceEndpoint, const [
          findDeviceStopFromPhone,
        ], encrypt: true);
      });
      return true;
    } catch (error) {
      log('✗ find device stop failed: $error');
      return false;
    }
  }

  static String _hex(Uint8List? bytes) => bytes == null
      ? 'none'
      : bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}

class _FindUnsupported implements Exception {
  const _FindUnsupported();

  @override
  String toString() => 'the strap does not list endpoint 0x001a';
}
