import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';

/// The Find strap states drawn in Pen.
enum FindStrapState { scanning, scanningAgain, results, noneFound, scanFailed }

/// One advertised device, with the rules the list draws from its address.
class ScanDevice {
  const ScanDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.isStrap,
    required this.near,
  });

  final String id;
  final String name;
  final int rssi;

  /// A strap advertises its own name; other watches in the room are not.
  final bool isStrap;

  /// Strong enough to pick now: -70 dBm or better.
  final bool near;
}

/// Setup step 4, first half: find the strap with a Bluetooth scan.
class FindStrapController extends GetxController {
  FindStrapController({
    required BandSessionService band,
    this.scanWindow = const Duration(seconds: 15),
  }) : _band = band;

  /// How long one discovery window stays open.
  final Duration scanWindow;

  final BandSessionService _band;

  /// A name containing this marks the strap; Pen badges it `STRAP`.
  static const String _strapNameMark = 'helio';

  /// Signal at or above this reads as near; Pen shows -48 near, -82 far.
  static const int nearRssi = -70;

  final state = FindStrapState.scanning.obs;
  final devices = <ScanDevice>[].obs;

  final _collected = <String, BandScanHit>{};
  StreamSubscription<List<BandScanHit>>? _hits;
  bool _scanning = false;

  /// The strongest strap in the current list, or null when only other
  /// watches answered.
  ScanDevice? get strap {
    ScanDevice? best;
    for (final device in devices) {
      if (!device.isStrap) continue;
      if (best == null || device.rssi > best.rssi) best = device;
    }
    return best;
  }

  @override
  void onInit() {
    super.onInit();
    _hits = _band.scanResults.listen(_collect);
    unawaited(scan());
  }

  @override
  void onClose() {
    unawaited(_hits?.cancel());
    unawaited(_band.stopScan());
    super.onClose();
  }

  void _collect(List<BandScanHit> hits) {
    if (!_scanning) return;
    for (final hit in hits) {
      if (hit.name.trim().isEmpty) continue;
      _collected[hit.id] = hit;
    }
  }

  /// Runs one discovery window. Results of the previous window stay on screen
  /// while a rescan runs, as Pen draws them.
  Future<void> scan() async {
    if (_scanning) return;
    _scanning = true;
    _collected.clear();
    state.value = devices.isEmpty
        ? FindStrapState.scanning
        : FindStrapState.scanningAgain;
    try {
      await _band.startScan(window: scanWindow);
      if (isClosed) return;
      _publish();
      state.value = devices.isEmpty
          ? FindStrapState.noneFound
          : FindStrapState.results;
    } catch (error) {
      AppLogger.instance.log('Setup scan failed', tag: 'setup', error: error);
      if (isClosed) return;
      state.value = FindStrapState.scanFailed;
    } finally {
      _scanning = false;
    }
  }

  void _publish() {
    final hits = _collected.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    devices.assignAll([
      for (final hit in hits)
        ScanDevice(
          id: hit.id,
          name: hit.name,
          rssi: hit.rssi,
          isStrap: hit.name.toLowerCase().contains(_strapNameMark),
          near: hit.rssi >= nearRssi,
        ),
    ]);
  }

  /// Saves the strongest strap for the connect step. Returns false when no
  /// strap answered or the save failed.
  Future<bool> pickStrap() async {
    final chosen = strap;
    if (chosen == null) return false;
    try {
      await _band.pairWith(chosen.id, name: chosen.name);
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Setup strap save failed',
        tag: 'setup',
        error: error,
      );
      return false;
    }
  }
}
