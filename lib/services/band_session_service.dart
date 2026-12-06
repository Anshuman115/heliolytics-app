import 'dart:async';

import 'package:get/get.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/link/band_session.dart';
import 'package:heliolytics/strap/link/band_session_lock.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

/// The strap link cannot be used now; [message] is user-facing. [failure] is
/// null when another operation holds the strap.
class BandUnavailable implements Exception {
  const BandUnavailable(this.message, {this.failure});

  final String message;
  final BandFailure? failure;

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

final _macPattern = RegExp(r'^[0-9A-F]{2}(:[0-9A-F]{2}){5}$');

class BandSessionService extends GetxService {
  BandSessionService({
    required BandSession session,
    required AuthKeyStorage auth,
  }) : _session = session,
       _auth = auth;

  final BandSession _session;
  final AuthKeyStorage _auth;
  Future<BandLink>? _connecting;

  final Rx<BandSessionSnapshot> snapshot = Rx<BandSessionSnapshot>(
    const BandSessionSnapshot(),
  );

  BandSessionSnapshot get _state => snapshot.value;
  set _state(BandSessionSnapshot next) => snapshot.value = next;

  @override
  void onClose() {
    unawaited(_session.disconnect());
    super.onClose();
  }

  /// Takes the operation lock for [op], connects, and returns the lease.
  ///
  /// Throws [BandUnavailable] when another operation holds the link or the
  /// strap cannot be reached.
  Future<BandLease> open(BandSessionOp op) async {
    final holder = _state.activeOp;
    final shared = op.canShareLinkHeldBy(holder);
    if (!shared) {
      final blocked = blockedReason(op, holder);
      if (blocked != null) throw BandUnavailable(blocked);
      _state = _state.copyWith(activeOp: op);
    }
    void releaseLock() {
      if (shared || _state.activeOp != op) return;
      _state = _state.copyWith(activeOp: BandSessionOp.none);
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
    final mac = await _auth.readMac();
    final key = await _auth.readBytes();
    if (mac == null || mac.isEmpty || key == null) _fail(BandFailure.notPaired);
    if (!_macPattern.hasMatch(mac)) _fail(BandFailure.invalidAddress);

    final BandLink link;
    if (_session.isReady) {
      link = _session.link!;
    } else {
      _state = _state.copyWith(
        linkState: BandLinkState.connecting,
        clearError: true,
      );
      final result = await _session.connect(mac: mac, authKey: key);
      switch (result) {
        case BandConnected(link: final connected):
          link = connected;
        case BandConnectFailed(:final failure):
          _fail(failure);
      }
      unawaited(link.lost.then((_) => _onLinkLost(link)));
    }
    _state = _state.copyWith(
      linkState: BandLinkState.connected,
      clearError: true,
    );
    return link;
  }

  Never _fail(BandFailure failure) {
    final message = bandFailureMessage(failure);
    _state = _state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: message,
      failure: failure,
    );
    throw BandUnavailable(message, failure: failure);
  }

  Future<void> disconnect() async {
    await _session.disconnect();
    _state = _state.copyWith(
      linkState: BandLinkState.disconnected,
      clearError: true,
    );
  }

  /// A link replaced or disconnected by the session is not "lost".
  void _onLinkLost(BandLink link) {
    if (!identical(_session.link, link)) return;
    _state = _state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: bandFailureMessage(BandFailure.linkLost),
      failure: BandFailure.linkLost,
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
    if (_state.activeOp != BandSessionOp.none) return;
    await disconnect();
  }
}
