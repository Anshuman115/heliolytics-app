import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/link/band_session.dart';
import 'package:heliolytics/strap/link/band_session_lock.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

final bandSessionTransportProvider = Provider<BandSession>(
  (ref) => BandSession(),
);

/// The strap link cannot be used now; [message] is user-facing.
class BandUnavailable implements Exception {
  const BandUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One operation's use of the connected strap link. Release it exactly once.
class BandLease {
  BandLease._(this.op, this.link, this._release);

  final BandSessionOp op;
  final BandLink link;
  final void Function() _release;
  bool _released = false;

  /// Runs [callback] if the strap link drops while this lease is held.
  void onLost(void Function() callback) {
    unawaited(
      link.lost.then((_) {
        if (!_released) callback();
      }),
    );
  }

  void release() {
    if (_released) return;
    _released = true;
    _release();
  }
}

class BandSessionNotifier extends Notifier<BandSessionSnapshot> {
  late BandSession _session;
  Future<BandLink>? _connecting;

  @override
  BandSessionSnapshot build() {
    ref.keepAlive();
    _session = ref.read(bandSessionTransportProvider);
    ref.onDispose(() => unawaited(_session.disconnect()));
    return const BandSessionSnapshot();
  }

  /// Takes the operation lock for [op], connects, and returns the lease.
  ///
  /// Throws [BandUnavailable] when another operation holds the link or the
  /// strap cannot be reached.
  Future<BandLease> open(BandSessionOp op) async {
    final holder = state.activeOp;
    final shared = op.canShareLinkHeldBy(holder);
    if (!shared) {
      final blocked = blockedReason(op, holder);
      if (blocked != null) throw BandUnavailable(blocked);
      state = state.copyWith(activeOp: op);
    }
    void releaseLock() {
      if (shared || state.activeOp != op) return;
      state = state.copyWith(activeOp: BandSessionOp.none);
    }

    try {
      return BandLease._(op, await _ensureConnected(), releaseLock);
    } catch (_) {
      releaseLock();
      rethrow;
    }
  }

  /// Runs [body] with the link leased for [op], releasing it afterwards.
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    final lease = await open(op);
    try {
      return await body(lease.link);
    } finally {
      lease.release();
    }
  }

  Future<BandLink> _ensureConnected() =>
      _connecting ??= _connect().whenComplete(() => _connecting = null);

  /// Stored MAC and key are read per attempt, so a re-paired strap is used.
  Future<BandLink> _connect() async {
    final auth = ref.read(authKeyStorageProvider);
    final mac = await auth.readMac();
    final key = await auth.readBytes();
    if (mac == null || mac.isEmpty || key == null) _fail('No strap paired');

    final BandLink link;
    if (_session.isReady) {
      link = _session.link!;
    } else {
      state = state.copyWith(
        linkState: BandLinkState.connecting,
        clearError: true,
      );
      final connected = await _session.connect(mac: mac, authKey: key);
      if (connected == null) {
        _fail(
          'Could not connect. Close the Zepp app if it is open, then retry.',
        );
      }
      link = connected;
      unawaited(link.lost.then((_) => _onLinkLost(link)));
    }
    state = state.copyWith(linkState: BandLinkState.connected, clearError: true);
    return link;
  }

  Never _fail(String message) {
    state = state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: message,
    );
    throw BandUnavailable(message);
  }

  Future<void> disconnect() async {
    await _session.disconnect();
    state = state.copyWith(
      linkState: BandLinkState.disconnected,
      clearError: true,
    );
  }

  /// A link replaced or disconnected by the session is not "lost".
  void _onLinkLost(BandLink link) {
    if (!identical(_session.link, link)) return;
    state = state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: 'Strap disconnected. Open the app to reconnect.',
    );
  }

  Future<void> onAppResumed() async {
    try {
      await _ensureConnected();
    } on BandUnavailable {
      // The snapshot already carries the reason; resume has no caller to tell.
    }
  }

  Future<void> onAppPaused() async {
    if (state.activeOp != BandSessionOp.none) return;
    await disconnect();
  }
}

final bandSessionProvider =
    NotifierProvider<BandSessionNotifier, BandSessionSnapshot>(
      BandSessionNotifier.new,
    );
