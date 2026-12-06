import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

class BandSession {
  BandLink? _link;

  BandLink? get link => _link;
  bool get isReady => _link?.isCommsReady ?? false;

  void _log(String msg) => AppLogger.instance.log(msg, tag: 'band_session');

  /// Replaces the current link with a freshly authenticated one, retrying
  /// once. Returns null when the strap cannot be reached.
  Future<BandLink?> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    await disconnect();
    try {
      var link = await _attempt(mac, authKey);
      if (link == null) {
        _log('• connect/auth retry');
        await Future<void>.delayed(const Duration(seconds: 1));
        link = await _attempt(mac, authKey);
      }
      return link;
    } catch (e) {
      _log('✗ connect: $e');
      await disconnect();
      return null;
    }
  }

  Future<BandLink?> _attempt(String mac, Uint8List authKey) async {
    final link = BandLink(_log);
    _link = link;
    if (await link.connectAndAuth(mac: mac, authKey: authKey) == null) {
      return link;
    }
    await disconnect();
    return null;
  }

  Future<void> disconnect() async {
    final link = _link;
    _link = null;
    if (link == null) return;
    try {
      await link.disconnect();
      _log('• disconnected');
    } catch (e) {
      _log('• disconnect error: $e');
    }
  }
}
