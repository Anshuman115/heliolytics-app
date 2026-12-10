import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

enum BandRadioState { ready, off, permissionMissing }

/// What the phone can do before any BLE call is made.
abstract interface class BandRadio {
  Future<BandRadioState> check();

  /// Bluetooth turning on ([BandRadioState.ready]) or off.
  Stream<BandRadioState> get changes;
}

class PlatformBandRadio implements BandRadio {
  const PlatformBandRadio();

  @override
  Future<BandRadioState> check() async {
    if (!await Permission.bluetoothConnect.status.isGranted) {
      return BandRadioState.permissionMissing;
    }
    final adapter = await FlutterBluePlus.adapterState.first;
    return switch (adapter) {
      BluetoothAdapterState.off ||
      BluetoothAdapterState.turningOff => BandRadioState.off,
      // Unknown states fall through to the transport.
      _ => BandRadioState.ready,
    };
  }

  @override
  Stream<BandRadioState> get changes => FlutterBluePlus.adapterState
      .where(
        (s) => s == BluetoothAdapterState.on || s == BluetoothAdapterState.off,
      )
      .map(
        (s) => s == BluetoothAdapterState.on
            ? BandRadioState.ready
            : BandRadioState.off,
      );
}

final bandRadioProvider = Provider<BandRadio>((_) => const PlatformBandRadio());
