import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// The Connect states drawn in OpenPencil.
enum ConnectState { connecting, authenticating, retrying, failed, connected }

/// Setup step 4, second half: connect to the strap picked in the scan.
///
/// The connection itself belongs to [BandSessionService]; this class only
/// mirrors its attempt phase and outcome for the screen.
class ConnectController extends GetxController {
  ConnectController({required BandSessionService band}) : _band = band;

  final BandSessionService _band;

  final state = ConnectState.connecting.obs;

  /// Why the attempt failed; the band service's own message.
  final failureMessage = RxnString();

  final strapName = RxnString();
  final strapMac = RxnString();

  /// The last battery the strap reported; null before any sync.
  final battery = RxnInt();

  late final Worker _phaseListen;
  late final Worker _snapshotListen;
  bool _inFlight = false;
  bool _left = false;

  @override
  void onInit() {
    super.onInit();
    _phaseListen = ever<BandConnectPhase?>(_band.connectPhase, _applyPhase);
    _snapshotListen = ever<BandSessionSnapshot>(_band.snapshot, _applySnapshot);
    unawaited(load());
  }

  @override
  void onClose() {
    _phaseListen.dispose();
    _snapshotListen.dispose();
    super.onClose();
  }

  /// Reads the stored strap, then connects.
  Future<void> load() async {
    strapName.value = await _band.savedStrapName();
    strapMac.value = await _band.savedStrapMac();
    battery.value = await _band.savedBattery();
    if (isClosed || _left) return;
    await connect();
  }

  /// Back while an attempt runs: ends it and the link it was opening.
  /// Nothing is published to the screen afterwards.
  Future<void> cancelAttempt() async {
    _left = true;
    if (!_inFlight) return;
    await _band.disconnect();
    // Leaving the page is not the owner disconnecting the strap.
    _band.endOwnerHold();
  }

  void _applyPhase(BandConnectPhase? phase) {
    if (phase == null || _left) return;
    if (state.value == ConnectState.connected ||
        state.value == ConnectState.failed) {
      return;
    }
    state.value = switch (phase) {
      BandConnectPhase.connecting => ConnectState.connecting,
      BandConnectPhase.authenticating => ConnectState.authenticating,
      BandConnectPhase.retrying => ConnectState.retrying,
    };
  }

  /// A link that drops after the attempt finished is a failure too.
  void _applySnapshot(BandSessionSnapshot snapshot) {
    if (_left || state.value != ConnectState.connected) return;
    if (snapshot.linkState != BandLinkState.error) return;
    failureMessage.value = snapshot.errorMessage;
    state.value = ConnectState.failed;
  }

  Future<void> connect() async {
    if (_inFlight) return;
    _inFlight = true;
    failureMessage.value = null;
    state.value = ConnectState.connecting;
    try {
      final lease = await _band.open(BandSessionOp.strapConfig);
      lease.release();
      if (isClosed || _left) return;
      state.value = ConnectState.connected;
      final saved = await _band.savedBattery();
      if (saved != null) battery.value = saved;
    } on BandUnavailable catch (error) {
      if (isClosed || _left) return;
      final failure = error.failure;
      failureMessage.value = failure == null
          ? error.message
          : bandFailureMessage(failure);
      state.value = ConnectState.failed;
    } catch (error) {
      AppLogger.instance.log(
        'Setup connect failed',
        tag: 'setup',
        error: error,
      );
      if (isClosed || _left) return;
      failureMessage.value = bandFailureMessage(BandFailure.unreachable);
      state.value = ConnectState.failed;
    } finally {
      _inFlight = false;
    }
  }

  Future<void> retry() => connect();
}
