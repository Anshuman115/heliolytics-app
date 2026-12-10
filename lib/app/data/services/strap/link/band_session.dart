import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';

sealed class BandConnectResult {
  const BandConnectResult();
}

final class BandConnected extends BandConnectResult {
  const BandConnected(this.link);
  final BandLink link;
}

final class BandConnectFailed extends BandConnectResult {
  const BandConnectFailed(this.failure);
  final BandFailure failure;
}

class BandSession {
  BandSession({
    BandLink Function(void Function(String) log)? createLink,
    Future<void> Function(Duration)? delay,
  }) : _createLink = createLink ?? BandLink.new,
       _delay = delay ?? Future<void>.delayed;

  final BandLink Function(void Function(String) log) _createLink;
  final Future<void> Function(Duration) _delay;

  BandLink? _link;

  /// Bumped by every [connect] and [disconnect]; an attempt whose number is
  /// no longer current was cancelled and must not hand out its link.
  int _generation = 0;

  /// The latest attempt, errors swallowed; the next attempt starts after it
  /// (including its cleanup) so only one physical client exists at a time.
  Future<void> _settled = Future<void>.value();

  BandLink? get link => _link;
  bool get isReady => _link?.isCommsReady ?? false;

  /// Called with each step of a connection attempt. The link reports the
  /// switch from opening the Bluetooth link to checking the auth key.
  void Function(BandConnectPhase)? onPhase;

  void _log(String msg) => AppLogger.instance.log(msg, tag: 'band_session');

  /// Replaces the current link with a freshly authenticated one, retrying
  /// once for an unreachable strap or a protocol failure.
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) {
    final gen = ++_generation;
    // Closes the superseded link at once, before the new attempt starts.
    final dropping = _drop();
    final previous = _settled;
    final attempt = _run(gen, dropping, previous, mac, authKey);
    _settled = attempt.then<void>((_) {}, onError: (Object _) {});
    return attempt;
  }

  static const _interrupted = BandConnectFailed(BandFailure.interrupted);

  Future<BandConnectResult> _run(
    int gen,
    Future<void> dropping,
    Future<void> previous,
    String mac,
    Uint8List authKey,
  ) async {
    await dropping;
    await previous;
    if (gen != _generation) return _interrupted;

    var (result, retry) = await _attempt(
      gen,
      mac,
      authKey,
      start: BandConnectPhase.connecting,
    );
    if (!retry) return result;
    _log('• connect/auth retry');
    if (gen == _generation) onPhase?.call(BandConnectPhase.retrying);
    await _delay(const Duration(seconds: 1));
    if (gen != _generation) return _interrupted;
    (result, _) = await _attempt(
      gen,
      mac,
      authKey,
      start: BandConnectPhase.retrying,
    );
    return result;
  }

  /// One link attempt. The flag says whether the failure may be retried.
  Future<(BandConnectResult, bool)> _attempt(
    int gen,
    String mac,
    Uint8List authKey, {
    required BandConnectPhase start,
  }) async {
    if (gen == _generation) onPhase?.call(start);
    final link = _createLink(_log);
    if (gen == _generation) {
      link.phaseTap = (phase) {
        if (gen == _generation) onPhase?.call(phase);
      };
    }
    _link = link;
    BandFailure? failure;
    var threw = false;
    try {
      failure = await link.connectAndAuth(mac: mac, authKey: authKey);
    } catch (e) {
      _log('✗ connect: $e');
      failure = BandFailure.unreachable;
      threw = true;
    }

    if (gen != _generation) {
      await _discard(link);
      return (_interrupted, false);
    }
    if (failure == null && !link.isCommsReady) {
      failure = BandFailure.unreachable;
    }
    if (failure != null) {
      await _discard(link);
      final retry =
          !threw &&
          (failure == BandFailure.unreachable ||
              failure == BandFailure.protocol);
      return (BandConnectFailed(failure), retry);
    }
    return (BandConnected(link), false);
  }

  /// Disconnects [link] only; the current link may already be a newer one.
  Future<void> _discard(BandLink link) async {
    try {
      await link.disconnect();
    } catch (e) {
      _log('• disconnect error: $e');
    }
    if (identical(_link, link)) _link = null;
  }

  Future<void> disconnect() {
    _generation++;
    return _drop();
  }

  Future<void> _drop() async {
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
