import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/pairing_curve_b163.dart';
import 'package:heliolytics/data/services/strap/link/gatt_framing.dart';
import 'package:heliolytics/data/services/strap/link/crypto.dart';
import 'package:heliolytics/data/services/strap/modules/strap_auth_info_module.dart';

/// ZeppOS / Huami-2021 auth handshake over logical endpoint 0x0082.
/// Transport-agnostic: the caller provides [writeChunk] (writes one BLE chunk
/// to char 0x0016) and feeds notifications from char 0x0017 into [onNotify].
///
/// On success, [sessionKey] (16 bytes) and [sequence] (uint32) are set — these
/// drive AES encryption/decryption of post-auth frames.
/// See docs/protocol/ble-protocol.md, step 4.
class DeviceHandshake {
  static const int endpoint = 0x0082;

  final Uint8List authKey;
  final Future<void> Function(Uint8List chunk) writeChunk;
  final void Function(String msg)? log;

  /// Receives every 0x0082 message that is not the public key reply or the
  /// session reply, so the app can keep its bytes (ticket 125).
  final void Function(Uint8List payload)? onUnknownFrame;
  void Function()? onSuccess;
  void Function(String reason)? onFailure;

  final GattChunkEncoder _encoder = GattChunkEncoder();
  final GattChunkDecoder _decoder = GattChunkDecoder();

  Uint8List? _priv;
  Uint8List? _pub;
  Uint8List? sessionKey;
  int? sequence;
  Completer<Uint8List?>? _authInfoWaiter;

  /// True once a reply to another app's handshake arrived. Every app on the
  /// phone shares one Bluetooth link to the strap, so the Zepp app connecting
  /// at the same moment gets its replies delivered here too, and the strap
  /// then refuses a proof made with the right key.
  bool _crossed = false;

  /// Why the handshake failed; set just before [onFailure] runs.
  BandFailure? failure;

  DeviceHandshake({
    required this.authKey,
    required this.writeChunk,
    this.log,
    this.onUnknownFrame,
    this.onSuccess,
    this.onFailure,
  }) {
    if (authKey.length != 16) {
      throw ArgumentError('authKey must be 16 bytes');
    }
  }

  /// Sends unencrypted `00` on endpoint 0x0082 and awaits its reply.
  Future<Uint8List?> requestAuthInfo({
    Duration timeout = strapAuthInfoTimeout,
  }) async {
    final waiter = Completer<Uint8List?>();
    _authInfoWaiter = waiter;
    try {
      await _send(Uint8List.fromList(strapAuthInfoRequest));
      return await waiter.future.timeout(timeout, onTimeout: () => null);
    } finally {
      if (identical(_authInfoWaiter, waiter)) {
        _authInfoWaiter = null;
      }
    }
  }

  /// Cancels an in-flight authorization info request when the link drops.
  void cancelAuthInfo() {
    final waiter = _authInfoWaiter;
    _authInfoWaiter = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete(null);
    }
  }

  Future<void> start() async {
    final kp = PairingCurveB163.generateKeypair();
    _priv = kp.$1;
    _pub = kp.$2;
    final payload = Uint8List(52)
      ..setRange(0, 4, const [0x04, 0x02, 0x00, 0x02])
      ..setRange(4, 52, _pub!);
    log?.call('auth: sending public key');
    await _send(payload);
  }

  Future<void> _send(Uint8List payload) async {
    for (final chunk in _encoder.encode(endpoint, payload)) {
      await writeChunk(chunk);
    }
  }

  /// Feed every notification value from char 0x0017 here.
  void onNotify(Uint8List value) {
    final frame = _decoder.feed(value);
    if (frame == null || frame.endpoint != endpoint) return;
    final p = frame.payload;
    if (p.length < 3 || p[0] != 0x10) {
      log?.call('auth: unexpected frame ${_hex(p)}');
      onUnknownFrame?.call(p);
      return;
    }
    final cmd = p[1];
    final status = p[2];
    if (cmd == 0x00) {
      final waiter = _authInfoWaiter;
      if (waiter != null && !waiter.isCompleted) {
        _authInfoWaiter = null;
        waiter.complete(p);
      } else {
        onUnknownFrame?.call(p);
      }
    } else if (cmd == 0x04) {
      _handlePubKeyReply(status, p);
    } else if (cmd == 0x05) {
      _handleSessionReply(status);
    } else {
      onUnknownFrame?.call(p);
    }
  }

  void _handlePubKeyReply(int status, Uint8List p) {
    final priv = _priv;
    if (priv == null || sessionKey != null) {
      _ignoreForeign('pub-key');
      return;
    }
    if (status != 0x01) {
      failure = _classify(status);
      _fail('pub-key reply status=0x${status.toRadixString(16)}');
      return;
    }
    if (p.length < 67) {
      failure = BandFailure.protocol;
      _fail('pub-key reply too short (${p.length})');
      return;
    }
    final random = Uint8List.fromList(p.sublist(3, 19));
    final remotePub = Uint8List.fromList(p.sublist(19, 67));
    final shared = PairingCurveB163.generateShared(priv, remotePub);
    sequence = ByteData.sublistView(shared, 0, 4).getUint32(0, Endian.little);
    final session = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      session[i] = shared[i + 8] ^ authKey[i];
    }
    sessionKey = session;
    // Note: CryptoUtils.aes128EcbEncrypt(input, key) — input first, key second.
    final enc1 = CryptoUtils.aes128EcbEncrypt(random, authKey);
    final enc2 = CryptoUtils.aes128EcbEncrypt(random, session);
    final cmd = Uint8List(33)
      ..[0] = 0x05
      ..setRange(1, 17, enc1)
      ..setRange(17, 33, enc2);
    log?.call('auth: derived session key, sending proof');
    _send(cmd);
  }

  void _handleSessionReply(int status) {
    if (sessionKey == null) {
      _ignoreForeign('session');
      return;
    }
    if (status != 0x01) {
      final reason = _classify(status);
      final crossed = _crossed && reason == BandFailure.keyRejected;
      // Not proof of a wrong key: a protocol failure is tried again.
      failure = crossed ? BandFailure.protocol : reason;
      _fail(
        'session reply status=0x${status.toRadixString(16)}'
        '${crossed ? ' after a crossed handshake' : ''}',
      );
      return;
    }
    log?.call('auth: SUCCESS');
    onSuccess?.call();
  }

  void _ignoreForeign(String kind) {
    _crossed = true;
    log?.call('auth: ignored a $kind reply to another handshake');
  }

  /// Maps a non-success auth reply status; unknown statuses are protocol.
  static BandFailure _classify(int status) => switch (status) {
    0x25 || 0x26 || 0x23 || 0x07 || 0x08 || 0x41 || 0x81 =>
      BandFailure.keyRejected,
    0x05 => BandFailure.workoutRunning,
    _ => BandFailure.protocol,
  };

  void _fail(String reason) {
    log?.call('auth: FAILED — $reason');
    onFailure?.call(reason);
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
