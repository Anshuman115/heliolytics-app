import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';

/// The Bluetooth states drawn in OpenPencil.
enum SetupBluetoothState { off, requesting, turnedOn, refused }

/// The Bluetooth step: reads the phone adapter, listens for changes and asks
/// the OS to switch the radio on.
class BluetoothController extends GetxController {
  BluetoothController({required BandSessionService band}) : _band = band;

  final BandSessionService _band;

  final _radio = Rxn<BandRadioState>();
  final bluetoothRequesting = false.obs;
  final bluetoothTurnOnFailed = false.obs;
  final bluetoothLoad = LoadStatus.loading.obs;
  StreamSubscription<BandRadioState>? _bluetoothChanges;

  @override
  void onInit() {
    super.onInit();
    _listenToBluetooth();
    unawaited(loadBluetooth());
  }

  @override
  void onClose() {
    unawaited(_bluetoothChanges?.cancel());
    super.onClose();
  }

  Future<void> loadBluetooth() async {
    bluetoothLoad.value = LoadStatus.loading;
    try {
      _radio.value = await _band.bluetoothState();
      bluetoothLoad.value = LoadStatus.ready;
    } catch (_) {
      bluetoothLoad.value = LoadStatus.failed;
    }
  }

  void _listenToBluetooth() {
    _bluetoothChanges ??= _band.bluetoothChanges.listen((state) {
      _radio.value = state;
    });
  }

  SetupBluetoothState get bluetoothState {
    if (bluetoothRequesting.value) return SetupBluetoothState.requesting;
    if (_radio.value == BandRadioState.ready) {
      return SetupBluetoothState.turnedOn;
    }
    if (bluetoothTurnOnFailed.value) return SetupBluetoothState.refused;
    return SetupBluetoothState.off;
  }

  /// Asks Android to switch Bluetooth on. A refused request (for example the
  /// Nearby permission is not granted yet) shows the refused state. The
  /// adapter is read again afterwards, so a radio that was switched on outside
  /// the app shows as on.
  Future<void> turnOnBluetooth() async {
    if (bluetoothRequesting.value) return;
    bluetoothRequesting.value = true;
    bluetoothTurnOnFailed.value = false;
    try {
      await _band.turnBluetoothOn();
    } catch (_) {
      bluetoothTurnOnFailed.value = true;
    } finally {
      await loadBluetooth();
      bluetoothRequesting.value = false;
    }
  }
}
