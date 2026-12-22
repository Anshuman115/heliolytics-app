import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// One advertisement heard during a Bluetooth discovery window.
class BandScanHit {
  const BandScanHit({required this.id, required this.name, required this.rssi});

  /// The platform device id; on Android the strap's Bluetooth address.
  final String id;

  /// The advertised name; empty when the device sends none.
  final String name;

  /// Signal strength in dBm.
  final int rssi;
}

/// The phone's Bluetooth discovery, outside any strap link.
abstract interface class BandScanner {
  /// Every advertisement list the phone reports while a window is open.
  Stream<List<BandScanHit>> get results;

  /// Runs one discovery window and completes when it ends. Throws when the
  /// phone cannot scan (Bluetooth off, Nearby permission missing).
  Future<void> start({required Duration window});

  Future<void> stop();
}

class PlatformBandScanner implements BandScanner {
  const PlatformBandScanner();

  /// Extra time the plugin gets to report the window ended.
  static const Duration _stopWait = Duration(seconds: 5);

  @override
  Stream<List<BandScanHit>> get results => FlutterBluePlus.scanResults.map(
    (results) => [
      for (final r in results)
        BandScanHit(
          id: r.device.remoteId.str,
          name: r.device.platformName,
          rssi: r.rssi,
        ),
    ],
  );

  @override
  Future<void> start({required Duration window}) async {
    await FlutterBluePlus.stopScan();
    final adapter = await FlutterBluePlus.adapterState.first;
    if (adapter != BluetoothAdapterState.on) {
      throw StateError('Bluetooth is off');
    }
    await FlutterBluePlus.startScan(timeout: window);
    try {
      await FlutterBluePlus.isScanning
          .where((scanning) => !scanning)
          .first
          .timeout(window + _stopWait);
    } on TimeoutException {
      await FlutterBluePlus.stopScan();
    }
  }

  @override
  Future<void> stop() => FlutterBluePlus.stopScan();
}
